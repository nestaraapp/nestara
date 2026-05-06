import { Firestore, Timestamp } from "firebase-admin/firestore";
import { DateTime } from "luxon";
import { isRuleActiveOn } from "./recurrence";

export interface AgendaEvent {
    title: string;
    timeText: string;
    color: string;
    sortKey: number;
}

export interface AgendaDay {
    label: string;
    events: AgendaEvent[];
    chores: { title: string; dueText: string }[];
}

export interface AgendaItem {
    title: string;
    listName: string;
    dueText: string;
}

export interface AgendaActivity {
    message: string;
    timeText: string;
}

export interface AgendaBadge {
    name: string;
    emoji: string;
}

export interface AgendaContext {
    name: string;
    intro: string;
    days: AgendaDay[];
    items: AgendaItem[];
    activity: AgendaActivity[];
    badges: AgendaBadge[];
    points: number;
    rank: number | null;
    leaderboardSize: number;
    sectionsEnabled: { days: boolean; tasks: boolean; lists: boolean; flow: boolean };
    unsubscribeUrl: string;
    weekLabel: string;
}

const COLOR_TOKENS: Record<string, string> = {
    navy: "#1F3247",
    sage: "#8FA68B",
    teal: "#4F7D7D",
    terracotta: "#C58463",
    plum: "#7B5C7E",
    slateBlue: "#6B7E94",
    rose: "#B07D7B",
    olive: "#857C56",
};

export function memberHexColor(token: string | undefined): string {
    if (!token) return COLOR_TOKENS.navy;
    return COLOR_TOKENS[token] ?? COLOR_TOKENS.navy;
}

const BADGE_LIBRARY: Record<string, { name: string; emoji: string }> = {
    firstSteps: { name: "First Steps", emoji: "🌱" },
    helpingHand: { name: "Helping Hand", emoji: "🛒" },
    threeDayStreak: { name: "Three-day streak", emoji: "🔥" },
    sevenDayStreak: { name: "Week-long streak", emoji: "🔥" },
    monthStreak: { name: "Month streak", emoji: "🔥" },
    mvpWeek: { name: "MVP of the Week", emoji: "⭐" },
    nineToFive: { name: "On Time", emoji: "⏰" },
    listLeader: { name: "List Leader", emoji: "📋" },
    cartCaptain: { name: "Cart Captain", emoji: "🛒" },
    centurion: { name: "Centurion", emoji: "💯" },
    quintet: { name: "Quintet", emoji: "🎯" },
    grandSlam: { name: "Grand Slam", emoji: "🏆" },
    earlyBird: { name: "Early Bird", emoji: "🌅" },
};

interface BuilderOptions {
    db: Firestore;
    familyId: string;
    memberId: string;
    now: DateTime;
    unsubscribeUrl: string;
}

export async function buildAgenda(options: BuilderOptions): Promise<AgendaContext> {
    const { db, familyId, memberId, now } = options;
    const memberSnap = await db.doc(`families/${familyId}/members/${memberId}`).get();
    if (!memberSnap.exists) {
        throw new Error("Member not found.");
    }
    const member = memberSnap.data() ?? {};
    const displayName = (member.displayName as string | undefined) ?? "there";
    const firstName = displayName.split(/\s+/)[0] || displayName;

    const sections = (member.emailPrefs?.sections as string[] | undefined) ??
        ["days", "tasks", "lists", "flow"];
    const sectionsEnabled = {
        days: sections.includes("days"),
        tasks: sections.includes("tasks"),
        lists: sections.includes("lists"),
        flow: sections.includes("flow"),
    };

    const startOfWindow = now.startOf("day");
    const endOfWindow = now.plus({ days: 7 }).endOf("day");
    const activityCutoff = now.minus({ days: 7 });

    const [eventsSnap, choresSnap, todoListsSnap, activitySnap, membersSnap] = await Promise.all([
        db.collection(`families/${familyId}/events`)
            .where("start", "<=", endOfWindow.toJSDate())
            .get(),
        db.collection(`families/${familyId}/chores`).where("active", "==", true).get(),
        db.collection(`families/${familyId}/todoLists`).where("archived", "==", false).get(),
        db.collection(`families/${familyId}/activity`)
            .orderBy("timestamp", "desc").limit(40).get(),
        db.collection(`families/${familyId}/members`).get(),
    ]);

    const memberColors = new Map<string, string>();
    for (const m of membersSnap.docs) {
        memberColors.set(m.id, memberHexColor(m.data().color as string | undefined));
    }
    const myColor = memberColors.get(memberId) ?? COLOR_TOKENS.navy;

    // ---------- Days bucket ----------
    const dayBuckets = new Map<string, AgendaDay>();
    const ensureBucket = (date: DateTime): AgendaDay => {
        const key = date.toFormat("yyyy-LL-dd");
        const existing = dayBuckets.get(key);
        if (existing) return existing;
        const created: AgendaDay = {
            label: dayLabel(date, now),
            events: [],
            chores: [],
        };
        dayBuckets.set(key, created);
        return created;
    };

    if (sectionsEnabled.days) {
        for (const doc of eventsSnap.docs) {
            const data = doc.data();
            const assigned = (data.assignedTo as string[] | undefined) ?? [];
            const isFamilyEvent = assigned.length === 0;
            if (!isFamilyEvent && !assigned.includes(memberId)) continue;
            const start = (data.start as Timestamp | undefined)?.toDate();
            const end = (data.end as Timestamp | undefined)?.toDate() ?? start;
            if (!start || !end) continue;
            const startDt = DateTime.fromJSDate(start, { zone: now.zoneName ?? "UTC" });
            if (startDt > endOfWindow) continue;
            if (startDt < startOfWindow) {
                const endDt = DateTime.fromJSDate(end, { zone: now.zoneName ?? "UTC" });
                if (endDt < startOfWindow) continue;
            }
            const eventColor = isFamilyEvent ?
                COLOR_TOKENS.navy :
                (memberColors.get(assigned[0]) ?? COLOR_TOKENS.navy);
            const bucket = ensureBucket(startDt);
            bucket.events.push({
                title: (data.title as string | undefined) ?? "",
                timeText: data.isAllDay ? "All day" : startDt.toFormat("h:mm a"),
                color: eventColor,
                sortKey: startDt.toMillis(),
            });
        }
    }

    // ---------- Chores bucket ----------
    if (sectionsEnabled.tasks) {
        for (let offset = 0; offset < 7; offset += 1) {
            const targetDay = startOfWindow.plus({ days: offset });
            for (const doc of choresSnap.docs) {
                const data = doc.data();
                if ((data.assignedTo as string | undefined) !== memberId) continue;
                const rrule = (data.recurrence as string | undefined) ?? "";
                const createdAt = (data.createdAt as Timestamp | undefined)?.toDate() ?? new Date(0);
                if (!isRuleActiveOn(rrule, createdAt, targetDay.toJSDate())) continue;
                const dueTime = (data.dueTime as string | undefined) ?? "23:59";
                const bucket = ensureBucket(targetDay);
                bucket.chores.push({
                    title: (data.title as string | undefined) ?? "",
                    dueText: dueTime,
                });
            }
        }
    }

    const days = Array.from(dayBuckets.entries())
        .sort(([a], [b]) => (a < b ? -1 : a > b ? 1 : 0))
        .map(([, value]) => {
            value.events.sort((a, b) => a.sortKey - b.sortKey);
            return value;
        });

    // ---------- List items ----------
    const items: AgendaItem[] = [];
    if (sectionsEnabled.lists) {
        const myLists = todoListsSnap.docs.filter((doc) => {
            const data = doc.data();
            const createdBy = data.createdBy as string | undefined;
            const assignedTo = (data.assignedTo as string[] | undefined) ?? [];
            const kind = (data.kind as string | undefined) ?? "yours";
            if (createdBy === memberId) return true;
            if (kind === "assigned" && assignedTo.includes(memberId)) return true;
            return false;
        });
        for (const listDoc of myLists) {
            const listName = (listDoc.data().name as string | undefined) ?? "";
            const itemsSnap = await listDoc.ref.collection("items")
                .where("completed", "==", false).get();
            for (const itemDoc of itemsSnap.docs) {
                const itemData = itemDoc.data();
                const due = (itemData.dueDate as Timestamp | undefined)?.toDate();
                if (!due) continue;
                const dueDt = DateTime.fromJSDate(due, { zone: now.zoneName ?? "UTC" });
                if (dueDt < startOfWindow || dueDt > endOfWindow) continue;
                items.push({
                    title: (itemData.title as string | undefined) ?? "",
                    listName,
                    dueText: dueDt.toFormat("EEE, MMM d"),
                });
            }
        }
        items.sort((a, b) => a.dueText.localeCompare(b.dueText));
    }

    // ---------- Activity ----------
    const activity: AgendaActivity[] = [];
    if (sectionsEnabled.flow) {
        for (const doc of activitySnap.docs) {
            const data = doc.data();
            const ts = (data.timestamp as Timestamp | undefined)?.toDate();
            if (!ts) continue;
            const tsDt = DateTime.fromJSDate(ts, { zone: now.zoneName ?? "UTC" });
            if (tsDt < activityCutoff) continue;
            activity.push({
                message: (data.message as string | undefined) ?? "",
                timeText: tsDt.toRelative({ base: now }) ?? tsDt.toFormat("MMM d"),
            });
            if (activity.length >= 6) break;
        }
    }

    // ---------- Points + rank ----------
    const monthlyByMember = membersSnap.docs.map((doc) => ({
        id: doc.id,
        points: (doc.data().monthlyPoints as number | undefined) ?? 0,
        name: (doc.data().displayName as string | undefined) ?? "",
    }));
    monthlyByMember.sort((a, b) => {
        if (a.points !== b.points) return b.points - a.points;
        return a.name.localeCompare(b.name);
    });
    const myEntry = monthlyByMember.find((entry) => entry.id === memberId);
    const myRank = myEntry ? monthlyByMember.indexOf(myEntry) + 1 : null;

    // ---------- Badges this week ----------
    const badges: AgendaBadge[] = [];
    const badgesSnap = await db.collection(`families/${familyId}/badges/${memberId}/earned`)
        .get();
    for (const doc of badgesSnap.docs) {
        const data = doc.data();
        const earned = (data.earnedAt as Timestamp | undefined)?.toDate();
        if (!earned) continue;
        const earnedDt = DateTime.fromJSDate(earned, { zone: now.zoneName ?? "UTC" });
        if (earnedDt < activityCutoff) continue;
        const badgeId = (data.badgeId as string | undefined) ?? doc.id;
        const meta = BADGE_LIBRARY[badgeId] ?? { name: badgeId, emoji: "✨" };
        badges.push(meta);
    }

    return {
        name: firstName,
        intro: introCopy(now),
        days,
        items,
        activity,
        badges,
        points: myEntry?.points ?? 0,
        rank: myRank,
        leaderboardSize: monthlyByMember.length,
        sectionsEnabled,
        unsubscribeUrl: options.unsubscribeUrl,
        weekLabel: weekLabel(now),
    };
    void myColor;
}

function dayLabel(date: DateTime, now: DateTime): string {
    if (date.hasSame(now, "day")) return "Today";
    if (date.hasSame(now.plus({ days: 1 }), "day")) return "Tomorrow";
    return date.toFormat("EEEE, MMM d");
}

function weekLabel(now: DateTime): string {
    const end = now.plus({ days: 6 });
    const sameMonth = now.month === end.month;
    if (sameMonth) {
        return `${now.toFormat("MMM d")} – ${end.toFormat("d")}`;
    }
    return `${now.toFormat("MMM d")} – ${end.toFormat("MMM d")}`;
}

function introCopy(now: DateTime): string {
    const weekday = now.weekday;
    const variants = [
        "Here's your week.",
        "A calm look at the days ahead.",
        "Your week, at a glance.",
        "Everything in one place for the week.",
        "A gentle map of what's next.",
    ];
    return variants[weekday % variants.length];
}
