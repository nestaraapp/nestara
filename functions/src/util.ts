import { Timestamp } from "firebase-admin/firestore";

export function todayKey(now: Date = new Date()): string {
    const year = now.getUTCFullYear();
    const month = String(now.getUTCMonth() + 1).padStart(2, "0");
    const day = String(now.getUTCDate()).padStart(2, "0");
    return `${year}-${month}-${day}`;
}

export function dueDateOnDay(dueTime: string, day: Date): Date | null {
    const parts = dueTime.split(":");
    if (parts.length !== 2) return null;
    const hour = Number(parts[0]);
    const minute = Number(parts[1]);
    if (Number.isNaN(hour) || Number.isNaN(minute)) return null;
    const result = new Date(day);
    result.setHours(hour, minute, 0, 0);
    return result;
}

export function pointsAwarded(basePoints: number, onTime: boolean): number {
    return onTime ? basePoints : Math.floor(basePoints / 2);
}

export function startOfUtcDay(now: Date = new Date()): Date {
    const day = new Date(now);
    day.setUTCHours(0, 0, 0, 0);
    return day;
}

export function tsFromDate(date: Date): Timestamp {
    return Timestamp.fromDate(date);
}
