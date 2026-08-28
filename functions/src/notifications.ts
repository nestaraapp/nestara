import { Timestamp, getFirestore } from "firebase-admin/firestore";
import { getMessaging, MulticastMessage } from "firebase-admin/messaging";
import { onDocumentCreated } from "firebase-functions/v2/firestore";
import { onCall, HttpsError } from "firebase-functions/v2/https";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { logger } from "firebase-functions/v2";

import { isRuleActiveOn } from "./recurrence";

interface NotifPayload {
    title: string;
    body: string;
    data: Record<string, string>;
}

const REGION = "us-central1";

async function memberAllows(
    familyId: string,
    memberId: string,
    flag: keyof MemberPrefs,
): Promise<{ tokens: string[]; allowed: boolean }> {
    const db = getFirestore();
    const memberSnap = await db.doc(`families/${familyId}/members/${memberId}`).get();
    if (!memberSnap.exists) return { tokens: [], allowed: false };
    const data = memberSnap.data() ?? {};
    const prefs = (data.notificationPrefs ?? {}) as Partial<MemberPrefs>;
    const allowed = prefs[flag] !== false;
    const tokens = ((data.deviceTokens as string[] | undefined) ?? []).filter((t) => !!t);
    return { tokens, allowed };
}

interface MemberPrefs {
    choreReminders: boolean;
    listAssignments: boolean;
    badgeUnlocks: boolean;
    newMembers: boolean;
}

async function sendToMember(
    familyId: string,
    memberId: string,
    flag: keyof MemberPrefs,
    payload: NotifPayload,
): Promise<void> {
    const { tokens, allowed } = await memberAllows(familyId, memberId, flag);
    if (!allowed || tokens.length === 0) return;
    await sendToTokens(tokens, payload);
}

async function sendToTokens(tokens: string[], payload: NotifPayload): Promise<void> {
    if (tokens.length === 0) return;
    const message: MulticastMessage = {
        tokens,
        notification: { title: payload.title, body: payload.body },
        data: payload.data,
    };
    try {
        const response = await getMessaging().sendEachForMulticast(message);
        const invalidTokens = response.responses
            .map((res, idx) => (!res.success ? tokens[idx] : null))
            .filter((token): token is string => token !== null);
        if (invalidTokens.length > 0) {
            logger.warn(`FCM rejected ${invalidTokens.length} tokens`, invalidTokens);
        }
    } catch (err) {
        logger.error("sendToTokens failed", err);
    }
}

// ---------------- choreReminderScheduler ----------------

export const choreReminderScheduler = onSchedule(
    { schedule: "*/5 * * * *", timeZone: "Etc/UTC", region: REGION },
    async () => {
        const db = getFirestore();
        const now = new Date();
        const families = await db.collection("families").get();
        let sent = 0;

        for (const familyDoc of families.docs) {
            const familyId = familyDoc.id;
            const choresSnap = await db
                .collection(`families/${familyId}/chores`)
                .where("active", "==", true)
                .get();
            for (const choreDoc of choresSnap.docs) {
                const chore = choreDoc.data();
                const assignedTo = chore.assignedTo as string | undefined;
                if (!assignedTo) continue;
                const dueTime = chore.dueTime as string | undefined;
                if (!dueTime) continue;
                const rrule = (chore.recurrence as string | undefined) ?? "";
                const createdAt =
                    (chore.createdAt as Timestamp | undefined)?.toDate() ?? new Date(0);
                if (!isRuleActiveOn(rrule, createdAt, now)) continue;
                const reminderAt = dueDateOnDay(dueTime, now);
                if (!reminderAt) continue;
                reminderAt.setMinutes(reminderAt.getMinutes() - 30);
                const minutesUntil = (reminderAt.getTime() - now.getTime()) / 60_000;
                if (minutesUntil < -2.5 || minutesUntil > 2.5) continue;

                const completionId = `${dateKey(now)}_${assignedTo}`;
                const completionRef = db.doc(
                    `families/${familyId}/chores/${choreDoc.id}/completions/${completionId}`,
                );
                const completion = await completionRef.get();
                if (completion.exists) continue;

                await sendToMember(familyId, assignedTo, "choreReminders", {
                    title: chore.title as string,
                    body: "A task is coming up in 30 minutes.",
                    data: { type: "chore", choreId: choreDoc.id, familyId },
                });
                sent += 1;
            }
        }
        logger.info(`choreReminderScheduler queued ${sent} reminders`);
    },
);

function dueDateOnDay(dueTime: string, day: Date): Date | null {
    const parts = dueTime.split(":");
    if (parts.length !== 2) return null;
    const hour = Number(parts[0]);
    const minute = Number(parts[1]);
    if (Number.isNaN(hour) || Number.isNaN(minute)) return null;
    const result = new Date(day);
    result.setHours(hour, minute, 0, 0);
    return result;
}

function dateKey(now: Date): string {
    const year = now.getUTCFullYear();
    const month = String(now.getUTCMonth() + 1).padStart(2, "0");
    const day = String(now.getUTCDate()).padStart(2, "0");
    return `${year}-${month}-${day}`;
}

// ---------------- onListItemCreated ----------------

export const onListItemCreated = onDocumentCreated(
    {
        document: "families/{familyId}/todoLists/{listId}/items/{itemId}",
        region: REGION,
    },
    async (event) => {
        const familyId = event.params.familyId;
        const listId = event.params.listId;
        const itemData = event.data?.data();
        if (!itemData) return;
        const db = getFirestore();
        const listDoc = await db.doc(`families/${familyId}/todoLists/${listId}`).get();
        if (!listDoc.exists) return;
        const list = listDoc.data() ?? {};
        const kind = (list.kind as string | undefined) ?? "yours";
        if (kind !== "assigned") return;
        const assignedTo = (list.assignedTo as string[] | undefined) ?? [];
        const createdBy = list.createdBy as string | undefined;
        const recipients = assignedTo.filter((uid) => uid !== createdBy);
        if (recipients.length === 0) return;

        const creatorSnap = createdBy ?
            await db.doc(`families/${familyId}/members/${createdBy}`).get() :
            null;
        const creatorName = (creatorSnap?.data()?.displayName as string | undefined) ?? "Someone";
        const listName = (list.name as string | undefined) ?? "a list";

        for (const memberId of recipients) {
            await sendToMember(familyId, memberId, "listAssignments", {
                title: "Added to a list",
                body: `${creatorName} added you to a list: ${listName}.`,
                data: { type: "list", listId, familyId },
            });
        }
    },
);

// ---------------- onBadgeEarned ----------------

const BADGE_NAMES: Record<string, string> = {
    firstSteps: "First Steps",
    helpingHand: "Helping Hand",
    threeDayStreak: "Three-day streak",
    sevenDayStreak: "Week-long streak",
    monthStreak: "Month streak",
    mvpWeek: "MVP of the Week",
    nineToFive: "On Time",
    listLeader: "List Leader",
    cartCaptain: "Cart Captain",
    centurion: "Centurion",
    quintet: "Quintet",
    grandSlam: "Grand Slam",
    earlyBird: "Early Bird",
};

export const onBadgeEarned = onDocumentCreated(
    {
        document: "families/{familyId}/badges/{userId}/earned/{badgeId}",
        region: REGION,
    },
    async (event) => {
        const familyId = event.params.familyId;
        const userId = event.params.userId;
        const data = event.data?.data();
        if (!data) return;
        const badgeId = (data.badgeId as string | undefined) ?? event.params.badgeId;
        const badgeName = BADGE_NAMES[badgeId] ?? badgeId;
        await sendToMember(familyId, userId, "badgeUnlocks", {
            title: "A new badge",
            body: `You earned a badge: ${badgeName}.`,
            data: { type: "badge", badgeId, familyId },
        });
    },
);

// ---------------- onMemberJoined ----------------

export const onMemberJoined = onDocumentCreated(
    {
        document: "families/{familyId}/members/{memberId}",
        region: REGION,
    },
    async (event) => {
        const familyId = event.params.familyId;
        const memberId = event.params.memberId;
        const data = event.data?.data();
        if (!data) return;
        const newMemberName = (data.displayName as string | undefined) ?? "Someone";
        const db = getFirestore();
        const membersSnap = await db.collection(`families/${familyId}/members`).get();
        for (const memberDoc of membersSnap.docs) {
            if (memberDoc.id === memberId) continue;
            await sendToMember(familyId, memberDoc.id, "newMembers", {
                title: "Your circle just grew",
                body: `Welcome, ${newMemberName} — your circle just grew.`,
                data: { type: "welcome", memberId, familyId },
            });
        }
    },
);

// ---------------- sendNudge ----------------

interface SendNudgeRequest {
    familyId: string;
    kind: "chore" | "todoItem";
    itemId: string;
}

const NUDGE_WINDOW_MS = 60 * 60 * 1000;

/**
 * A parent sends one calm reminder about a task or an assigned list item.
 * Rate limited to one nudge per item per recipient per hour; the timestamp lives on
 * the item doc and is written here so clients never need write access to it.
 * Nudges award no points and are deliberately kept out of the activity feed.
 */
export const sendNudge = onCall<SendNudgeRequest, Promise<{ sent: boolean }>>(
    { region: REGION },
    async (request) => {
        const auth = request.auth;
        if (!auth) {
            throw new HttpsError("unauthenticated", "Sign in first.");
        }
        const { familyId, kind, itemId } = request.data ?? ({} as SendNudgeRequest);
        if (!familyId || !itemId || (kind !== "chore" && kind !== "todoItem")) {
            throw new HttpsError("invalid-argument", "Missing familyId, kind or itemId.");
        }

        const db = getFirestore();
        const memberSnap = await db.doc(`families/${familyId}/members/${auth.uid}`).get();
        if (!memberSnap.exists) {
            throw new HttpsError("permission-denied", "Not a member of this circle.");
        }
        if ((memberSnap.data() ?? {}).role !== "parent") {
            throw new HttpsError("permission-denied", "Only parents can send reminders.");
        }

        const itemRef = kind === "chore" ?
            db.doc(`families/${familyId}/chores/${itemId}`) :
            db.doc(`families/${familyId}/todoItems/${itemId}`);
        const itemSnap = await itemRef.get();
        if (!itemSnap.exists) {
            throw new HttpsError("not-found", "That item is no longer here.");
        }
        const itemData = itemSnap.data() ?? {};

        const targetId = itemData.assignedTo as string | undefined;
        if (!targetId) {
            throw new HttpsError("failed-precondition", "Nothing to remind about.");
        }
        if (targetId === auth.uid) {
            throw new HttpsError("failed-precondition", "That one is yours already.");
        }
        if (kind === "chore" && itemData.active === false) {
            throw new HttpsError("failed-precondition", "That task is no longer active.");
        }
        if (kind === "todoItem" && itemData.status !== "pending") {
            throw new HttpsError("failed-precondition", "That item is already wrapped up.");
        }

        const title = (itemData.title as string | undefined) ?? "Something";
        const now = Date.now();

        // The window is per item per recipient, so two parents can't double up.
        await db.runTransaction(async (tx) => {
            const fresh = await tx.get(itemRef);
            const nudges = (fresh.data() ?? {}).lastNudgeAt as
                Record<string, Timestamp> | undefined;
            const previous = nudges?.[targetId];
            if (previous && now - previous.toMillis() < NUDGE_WINDOW_MS) {
                throw new HttpsError(
                    "resource-exhausted",
                    "A reminder went out recently.",
                );
            }
            tx.set(
                itemRef,
                { lastNudgeAt: { [targetId]: Timestamp.fromMillis(now) } },
                { merge: true },
            );
        });

        await sendToMember(familyId, targetId, "choreReminders", {
            title: "A little reminder",
            body: `"${title}" is waiting when you're ready.`,
            data: { type: "nudge", kind, itemId, familyId },
        });

        return { sent: true };
    },
);
