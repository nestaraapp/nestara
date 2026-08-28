import { initializeApp } from "firebase-admin/app";
import { getFirestore, FieldValue, Timestamp } from "firebase-admin/firestore";
import { onCall, HttpsError } from "firebase-functions/v2/https";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { logger } from "firebase-functions/v2";
import { Resend } from "resend";

import { isRuleActiveOn } from "./recurrence";
import { dueDateOnDay, pointsAwarded, todayKey, tsFromDate } from "./util";

initializeApp();
const db = getFirestore();

export {
    generateAgendaPreview,
    manageEmailPrefs,
    weeklyEmailDispatcher,
} from "./weeklyEmail";

export {
    choreReminderScheduler,
    onBadgeEarned,
    onListItemCreated,
    onMemberJoined,
    sendNudge,
} from "./notifications";

export {
    submitTodoItem,
    approveTodoItem,
    rejectTodoItem,
    expireTodoItems,
} from "./todoItems";

// region: us-central1 by default. SendGrid env vars resolved per-function.

// ---------------- awardPointsForCompletion ----------------

interface AwardPointsRequest {
    familyId: string;
    choreId: string;
    photoUrl?: string | null;
    delegated?: boolean;
}

interface AwardPointsResponse {
    pointsAwarded: number;
    onTime: boolean;
    completionId: string;
}

export const awardPointsForCompletion = onCall<AwardPointsRequest, Promise<AwardPointsResponse>>(
    { region: "us-central1" },
    async (request) => {
        const auth = request.auth;
        if (!auth) {
            throw new HttpsError("unauthenticated", "Sign in first.");
        }
        const { familyId, choreId, photoUrl, delegated } = request.data ?? {};
        if (!familyId || !choreId) {
            throw new HttpsError("invalid-argument", "Missing familyId or choreId.");
        }

        const memberRef = db.doc(`families/${familyId}/members/${auth.uid}`);
        const choreRef = db.doc(`families/${familyId}/chores/${choreId}`);

        const [memberSnap, choreSnap] = await Promise.all([
            memberRef.get(),
            choreRef.get(),
        ]);
        if (!memberSnap.exists) {
            throw new HttpsError("permission-denied", "Not a member of this circle.");
        }
        if (!choreSnap.exists) {
            throw new HttpsError("not-found", "Task not found.");
        }
        const memberData = memberSnap.data() ?? {};
        const choreData = choreSnap.data() ?? {};
        const role = memberData.role as string | undefined;
        const assignedTo = choreData.assignedTo as string | undefined;
        const isAssignee = assignedTo === auth.uid;
        const isParent = role === "parent";
        if (!isAssignee && !isParent) {
            throw new HttpsError("permission-denied", "This task is for someone else.");
        }
        if (choreData.photoRequired === true && !photoUrl) {
            throw new HttpsError("failed-precondition", "This task needs a photo.");
        }

        const now = new Date();
        const dateKey = todayKey(now);
        // The completer is whoever signed in, even when a parent marks complete on their behalf.
        // The completion id keys on the assignee so duplicates are blocked per chore-assignee-day.
        const completionAssignee = isAssignee ? auth.uid : (assignedTo ?? auth.uid);
        const completionId = `${dateKey}_${completionAssignee}`;
        const completionRef = choreRef.collection("completions").doc(completionId);

        const dueTime = (choreData.dueTime as string | undefined) ?? "23:59";
        const due = dueDateOnDay(dueTime, now);
        const onTime = due ? now.getTime() <= due.getTime() : true;
        const basePoints = (choreData.points as number | undefined) ?? 0;
        const awarded = pointsAwarded(basePoints, onTime);

        const activityRef = db.collection(`families/${familyId}/activity`).doc();
        const memberWriteRef = db.doc(`families/${familyId}/members/${completionAssignee}`);
        const completerName = (memberData.displayName as string | undefined) ?? "Someone";
        const assigneeName = isAssignee ?
            completerName :
            ((await memberWriteRef.get()).data()?.displayName as string | undefined) ?? completerName;
        const choreTitle = (choreData.title as string | undefined) ?? "a task";

        try {
            await db.runTransaction(async (tx) => {
                const existing = await tx.get(completionRef);
                if (existing.exists) {
                    throw new HttpsError("already-exists", "Already completed today.");
                }
                tx.set(completionRef, {
                    choreId,
                    date: dateKey,
                    completedBy: completionAssignee,
                    completedAt: tsFromDate(now),
                    photoUrl: photoUrl ?? null,
                    onTime,
                    pointsAwarded: awarded,
                    approved: choreData.photoRequired !== true,
                });
                tx.update(memberWriteRef, {
                    points: FieldValue.increment(awarded),
                    monthlyPoints: FieldValue.increment(awarded),
                });
                const isDelegate = !isAssignee && isParent && delegated === true;
                const message = isDelegate ?
                    `${completerName} marked ${choreTitle} complete for ${assigneeName}` :
                    `${assigneeName} completed ${choreTitle}`;
                tx.set(activityRef, {
                    type: "chore",
                    userId: completionAssignee,
                    refId: choreId,
                    message,
                    timestamp: tsFromDate(now),
                    points: awarded,
                    photoUrl: photoUrl ?? null,
                });
            });
        } catch (err) {
            if (err instanceof HttpsError) throw err;
            logger.error("awardPointsForCompletion transaction failed", err);
            throw new HttpsError("internal", "Could not record completion.");
        }

        return { pointsAwarded: awarded, onTime, completionId };
    },
);

// ---------------- resetStreaksDaily ----------------

export const resetStreaksDaily = onSchedule(
    { schedule: "0 4 * * *", timeZone: "Etc/UTC", region: "us-central1" },
    async () => {
        const now = new Date();
        const yesterday = new Date(now);
        yesterday.setUTCDate(yesterday.getUTCDate() - 1);
        yesterday.setUTCHours(0, 0, 0, 0);
        const yesterdayKey = todayKey(yesterday);

        const families = await db.collection("families").get();
        let resetCount = 0;

        for (const familyDoc of families.docs) {
            const familyId = familyDoc.id;
            const choresSnap = await db
                .collection(`families/${familyId}/chores`)
                .where("active", "==", true)
                .get();

            const dueByMember = new Map<string, string[]>();
            for (const choreDoc of choresSnap.docs) {
                const data = choreDoc.data();
                const rrule = (data.recurrence as string | undefined) ?? "";
                const assignedTo = data.assignedTo as string | undefined;
                if (!assignedTo) continue;
                const createdAt = (data.createdAt as Timestamp | undefined)?.toDate() ?? new Date(0);
                if (!isRuleActiveOn(rrule, createdAt, yesterday)) continue;
                const list = dueByMember.get(assignedTo) ?? [];
                list.push(choreDoc.id);
                dueByMember.set(assignedTo, list);
            }

            for (const [memberId, choreIds] of dueByMember.entries()) {
                let allOnTime = true;
                for (const choreId of choreIds) {
                    const completionId = `${yesterdayKey}_${memberId}`;
                    const completionRef = db.doc(
                        `families/${familyId}/chores/${choreId}/completions/${completionId}`,
                    );
                    const snap = await completionRef.get();
                    if (!snap.exists || snap.data()?.onTime !== true) {
                        allOnTime = false;
                        break;
                    }
                }
                if (allOnTime) continue;
                const memberRef = db.doc(`families/${familyId}/members/${memberId}`);
                await memberRef.update({ streakCount: 0 });
                resetCount += 1;
            }
        }
        logger.info(`resetStreaksDaily: reset ${resetCount} streaks`);
    },
);

// ---------------- archiveMonthlyPoints ----------------

export const archiveMonthlyPoints = onSchedule(
    { schedule: "1 0 1 * *", timeZone: "Etc/UTC", region: "us-central1" },
    async () => {
        const now = new Date();
        // We are running on day 1 of month N, so archive month N-1.
        const archived = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth() - 1, 1));
        const monthKey = `${archived.getUTCFullYear()}-${String(archived.getUTCMonth() + 1).padStart(2, "0")}`;

        const families = await db.collection("families").get();
        let archivedCount = 0;

        for (const familyDoc of families.docs) {
            const familyId = familyDoc.id;
            const membersSnap = await db.collection(`families/${familyId}/members`).get();
            for (const memberDoc of membersSnap.docs) {
                const memberId = memberDoc.id;
                const data = memberDoc.data();
                const monthlyPoints = (data.monthlyPoints as number | undefined) ?? 0;
                const historyRef = db.doc(
                    `families/${familyId}/members/${memberId}/monthlyHistory/${monthKey}`,
                );
                await historyRef.set({
                    monthKey,
                    points: monthlyPoints,
                    archivedAt: tsFromDate(now),
                });
                await memberDoc.ref.update({ monthlyPoints: 0 });
                archivedCount += 1;
            }
        }
        logger.info(`archiveMonthlyPoints: archived ${archivedCount} member months for ${monthKey}`);
    },
);

// ---------------- sendTestEmail ----------------

interface TestEmailRequest {
    to: string;
    subject?: string;
    body?: string;
}

interface TestEmailResponse {
    sent: boolean;
}

export const sendTestEmail = onCall<TestEmailRequest, Promise<TestEmailResponse>>(
    { region: "us-central1", secrets: [] },
    async (request) => {
        if (!request.auth) {
            throw new HttpsError("unauthenticated", "Sign in first.");
        }
        const { to, subject, body } = request.data ?? {};
        if (!to || typeof to !== "string") {
            throw new HttpsError("invalid-argument", "Provide a recipient email.");
        }
        const apiKey = process.env.RESEND_API_KEY;
        const from = process.env.RESEND_FROM;
        const fromName = process.env.RESEND_FROM_NAME ?? "Nestara";
        if (!apiKey || !from) {
            throw new HttpsError("failed-precondition", "Resend is not configured.");
        }
        const resend = new Resend(apiKey);
        try {
            const result = await resend.emails.send({
                from: `${fromName} <${from}>`,
                to: [to],
                subject: subject ?? "A note from Nestara",
                text: body ?? "This is a test email from Nestara — your wiring works.",
            });
            if (result.error) {
                logger.error("sendTestEmail Resend error", result.error);
                throw new HttpsError("internal", "Could not send the email.");
            }
        } catch (err) {
            if (err instanceof HttpsError) throw err;
            logger.error("sendTestEmail failed", err);
            throw new HttpsError("internal", "Could not send the email.");
        }
        return { sent: true };
    },
);
