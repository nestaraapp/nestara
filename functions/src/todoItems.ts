import { getFirestore, FieldValue, Timestamp } from "firebase-admin/firestore";
import { onCall, HttpsError } from "firebase-functions/v2/https";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { logger } from "firebase-functions/v2";

import { tsFromDate } from "./util";

const db = () => getFirestore();

interface TodoItemRequest {
    itemId: string;
    familyId: string;
}

interface SubmitRequest extends TodoItemRequest {
    photoUrl?: string | null;
}

interface RejectRequest extends TodoItemRequest {
    reason?: string | null;
}

async function loadMember(familyId: string, uid: string) {
    const memberRef = db().doc(`families/${familyId}/members/${uid}`);
    const snap = await memberRef.get();
    if (!snap.exists) {
        throw new HttpsError("permission-denied", "Not a member of this circle.");
    }
    return { ref: memberRef, data: snap.data() ?? {} };
}

// ---------------- submitTodoItem ----------------

export const submitTodoItem = onCall<SubmitRequest, Promise<{ status: string }>>(
    { region: "us-central1" },
    async (request) => {
        const auth = request.auth;
        if (!auth) {
            throw new HttpsError("unauthenticated", "Sign in first.");
        }
        const { itemId, familyId, photoUrl } = request.data ?? {};
        if (!itemId || !familyId) {
            throw new HttpsError("invalid-argument", "Missing itemId or familyId.");
        }

        const member = await loadMember(familyId, auth.uid);
        const memberName = (member.data.displayName as string | undefined) ?? "Someone";

        const itemRef = db().doc(`families/${familyId}/todoItems/${itemId}`);
        const activityRef = db().collection(`families/${familyId}/activity`).doc();
        const now = new Date();

        const finalStatus = await db().runTransaction(async (tx) => {
            const itemSnap = await tx.get(itemRef);
            if (!itemSnap.exists) {
                throw new HttpsError("not-found", "Item not found.");
            }
            const item = itemSnap.data() ?? {};
            const kind = item.kind as string | undefined;
            const status = item.status as string | undefined;
            const assignedTo = item.assignedTo as string | undefined;
            const photoRequired = item.photoRequired === true;
            const points = (item.points as number | undefined) ?? 0;
            const title = (item.title as string | undefined) ?? "an item";

            if (kind === "personal") {
                throw new HttpsError("failed-precondition", "Personal items can't be submitted.");
            }
            if (status !== "pending") {
                throw new HttpsError("failed-precondition", "This item isn't open right now.");
            }
            if (kind === "assigned") {
                if (assignedTo !== auth.uid) {
                    throw new HttpsError("permission-denied", "This task is for someone else.");
                }
            } else if (kind === "upForGrabs") {
                // first-wins: any family member can submit while pending
            } else {
                throw new HttpsError("invalid-argument", "Unknown item kind.");
            }
            if (photoRequired && !photoUrl) {
                throw new HttpsError("failed-precondition", "This item needs a photo.");
            }

            // Auto-complete path: assigned without photo proof → completed + points.
            if (kind === "assigned" && !photoRequired) {
                tx.update(itemRef, {
                    status: "completed",
                    completedBy: auth.uid,
                    completedAt: tsFromDate(now),
                    rejectedReason: FieldValue.delete(),
                });
                tx.update(db().doc(`families/${familyId}/members/${auth.uid}`), {
                    points: FieldValue.increment(points),
                    monthlyPoints: FieldValue.increment(points),
                });
                tx.set(activityRef, {
                    type: "todoItem",
                    userId: auth.uid,
                    refId: itemId,
                    message: `${memberName} completed ${title}`,
                    timestamp: tsFromDate(now),
                    points,
                    photoUrl: null,
                });
                return "completed";
            }

            // Photo-required path: enter submitted state.
            tx.update(itemRef, {
                status: "submitted",
                completedBy: auth.uid,
                completedAt: tsFromDate(now),
                photoUrl: photoUrl ?? null,
                rejectedReason: FieldValue.delete(),
            });
            if (kind === "upForGrabs") {
                tx.set(activityRef, {
                    type: "todoItem",
                    userId: auth.uid,
                    refId: itemId,
                    message: `${memberName} submitted Up for Grabs item: ${title}`,
                    timestamp: tsFromDate(now),
                    points: 0,
                    photoUrl: photoUrl ?? null,
                });
            }
            return "submitted";
        });

        return { status: finalStatus };
    },
);

// ---------------- approveTodoItem ----------------

export const approveTodoItem = onCall<TodoItemRequest, Promise<{ status: string }>>(
    { region: "us-central1" },
    async (request) => {
        const auth = request.auth;
        if (!auth) {
            throw new HttpsError("unauthenticated", "Sign in first.");
        }
        const { itemId, familyId } = request.data ?? {};
        if (!itemId || !familyId) {
            throw new HttpsError("invalid-argument", "Missing itemId or familyId.");
        }

        const member = await loadMember(familyId, auth.uid);
        if (member.data.role !== "parent") {
            throw new HttpsError("permission-denied", "Only a parent can approve.");
        }

        const itemRef = db().doc(`families/${familyId}/todoItems/${itemId}`);
        const activityRef = db().collection(`families/${familyId}/activity`).doc();
        const now = new Date();

        await db().runTransaction(async (tx) => {
            const itemSnap = await tx.get(itemRef);
            if (!itemSnap.exists) {
                throw new HttpsError("not-found", "Item not found.");
            }
            const item = itemSnap.data() ?? {};
            if (item.status !== "submitted") {
                throw new HttpsError("failed-precondition", "Nothing to approve here.");
            }
            const completedBy = item.completedBy as string | undefined;
            if (!completedBy) {
                throw new HttpsError("failed-precondition", "No submitter on record.");
            }
            const points = (item.points as number | undefined) ?? 0;
            const title = (item.title as string | undefined) ?? "an item";
            const photoUrl = (item.photoUrl as string | null | undefined) ?? null;

            const submitterRef = db().doc(`families/${familyId}/members/${completedBy}`);
            const submitterSnap = await tx.get(submitterRef);
            const submitterName = (submitterSnap.data()?.displayName as string | undefined) ??
                "Someone";

            tx.update(itemRef, {
                status: "approved",
                approvedBy: auth.uid,
                approvedAt: tsFromDate(now),
            });
            tx.update(submitterRef, {
                points: FieldValue.increment(points),
                monthlyPoints: FieldValue.increment(points),
            });
            tx.set(activityRef, {
                type: "todoItem",
                userId: completedBy,
                refId: itemId,
                message: `${submitterName} completed ${title}`,
                timestamp: tsFromDate(now),
                points,
                photoUrl,
            });
        });

        return { status: "approved" };
    },
);

// ---------------- rejectTodoItem ----------------

export const rejectTodoItem = onCall<RejectRequest, Promise<{ status: string }>>(
    { region: "us-central1" },
    async (request) => {
        const auth = request.auth;
        if (!auth) {
            throw new HttpsError("unauthenticated", "Sign in first.");
        }
        const { itemId, familyId, reason } = request.data ?? {};
        if (!itemId || !familyId) {
            throw new HttpsError("invalid-argument", "Missing itemId or familyId.");
        }

        const member = await loadMember(familyId, auth.uid);
        if (member.data.role !== "parent") {
            throw new HttpsError("permission-denied", "Only a parent can reject.");
        }

        const itemRef = db().doc(`families/${familyId}/todoItems/${itemId}`);

        await db().runTransaction(async (tx) => {
            const itemSnap = await tx.get(itemRef);
            if (!itemSnap.exists) {
                throw new HttpsError("not-found", "Item not found.");
            }
            const item = itemSnap.data() ?? {};
            if (item.status !== "submitted") {
                throw new HttpsError("failed-precondition", "Nothing to reject here.");
            }
            tx.update(itemRef, {
                status: "pending",
                completedBy: FieldValue.delete(),
                completedAt: FieldValue.delete(),
                photoUrl: FieldValue.delete(),
                rejectedReason: reason && reason.trim().length > 0 ? reason.trim() : FieldValue.delete(),
            });
        });

        return { status: "pending" };
    },
);

// ---------------- expireTodoItems ----------------

export const expireTodoItems = onSchedule(
    { schedule: "0 * * * *", timeZone: "Etc/UTC", region: "us-central1" },
    async () => {
        const now = new Date();
        const nowTs = Timestamp.fromDate(now);
        const families = await db().collection("families").get();
        let expired = 0;

        for (const familyDoc of families.docs) {
            const familyId = familyDoc.id;
            const overdueSnap = await db()
                .collection(`families/${familyId}/todoItems`)
                .where("status", "==", "pending")
                .where("kind", "in", ["assigned", "upForGrabs"])
                .where("dueDate", "<=", nowTs)
                .get();

            for (const itemDoc of overdueSnap.docs) {
                const item = itemDoc.data();
                const kind = item.kind as string;
                const title = (item.title as string | undefined) ?? "an item";
                const assignedTo = item.assignedTo as string | undefined;

                let message: string;
                let userIdForFeed: string;
                if (kind === "assigned" && assignedTo) {
                    const memberSnap = await db()
                        .doc(`families/${familyId}/members/${assignedTo}`)
                        .get();
                    const name = (memberSnap.data()?.displayName as string | undefined) ?? "Someone";
                    message = `${name} missed: ${title}`;
                    userIdForFeed = assignedTo;
                } else {
                    message = `Up for Grabs missed: ${title}`;
                    userIdForFeed = "";
                }

                const batch = db().batch();
                batch.update(itemDoc.ref, { status: "missed" });
                const activityRef = db().collection(`families/${familyId}/activity`).doc();
                batch.set(activityRef, {
                    type: "todoItem",
                    userId: userIdForFeed,
                    refId: itemDoc.id,
                    message,
                    timestamp: tsFromDate(now),
                    points: 0,
                    photoUrl: null,
                });
                await batch.commit();
                expired += 1;
            }
        }
        logger.info(`expireTodoItems: marked ${expired} items missed`);
    },
);
