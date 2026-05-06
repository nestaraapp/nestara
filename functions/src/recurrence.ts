type Frequency = "DAILY" | "WEEKLY" | "MONTHLY";

const WEEKDAY_TO_INDEX: Record<string, number> = {
    SU: 0,
    MO: 1,
    TU: 2,
    WE: 3,
    TH: 4,
    FR: 5,
    SA: 6,
};

interface ParsedRule {
    freq: Frequency;
    interval: number;
    byDay: number[];
    until: Date | null;
    count: number | null;
}

export function parseRRule(rrule: string): ParsedRule | null {
    let freq: Frequency | null = null;
    let interval = 1;
    let byDay: number[] = [];
    let until: Date | null = null;
    let count: number | null = null;

    for (const pair of rrule.split(";")) {
        const idx = pair.indexOf("=");
        if (idx <= 0) continue;
        const key = pair.slice(0, idx).toUpperCase();
        const value = pair.slice(idx + 1).toUpperCase();
        if (key === "FREQ") {
            if (value === "DAILY" || value === "WEEKLY" || value === "MONTHLY") {
                freq = value;
            }
        } else if (key === "INTERVAL") {
            const parsed = Number(value);
            if (!Number.isNaN(parsed) && parsed >= 1) interval = parsed;
        } else if (key === "BYDAY") {
            byDay = value
                .split(",")
                .map((part) => WEEKDAY_TO_INDEX[part.trim()])
                .filter((day) => day !== undefined);
        } else if (key === "UNTIL") {
            until = parseUntil(value);
        } else if (key === "COUNT") {
            const parsed = Number(value);
            if (!Number.isNaN(parsed) && parsed > 0) count = parsed;
        }
    }
    if (!freq) return null;
    return { freq, interval, byDay, until, count };
}

function parseUntil(value: string): Date | null {
    const compact = /^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})Z?)?$/;
    const match = compact.exec(value);
    if (!match) return null;
    const [, y, m, d, hh, mm, ss] = match;
    return new Date(Date.UTC(
        Number(y),
        Number(m) - 1,
        Number(d),
        Number(hh ?? "0"),
        Number(mm ?? "0"),
        Number(ss ?? "0"),
    ));
}

function startOfUtcDay(date: Date): Date {
    const d = new Date(date);
    d.setUTCHours(0, 0, 0, 0);
    return d;
}

function daysBetween(a: Date, b: Date): number {
    const ms = startOfUtcDay(b).getTime() - startOfUtcDay(a).getTime();
    return Math.round(ms / 86_400_000);
}

export function isRuleActiveOn(
    rrule: string,
    anchor: Date,
    targetDay: Date,
): boolean {
    const rule = parseRRule(rrule);
    if (!rule) return false;
    const target = startOfUtcDay(targetDay);
    const anchorDay = startOfUtcDay(anchor);
    if (target < anchorDay) return false;
    if (rule.until && target > startOfUtcDay(rule.until)) return false;

    if (rule.freq === "DAILY") {
        const diff = daysBetween(anchorDay, target);
        return diff >= 0 && diff % Math.max(1, rule.interval) === 0;
    }
    if (rule.freq === "WEEKLY") {
        const targetWeekday = target.getUTCDay();
        const allowedDays = rule.byDay.length > 0 ?
            rule.byDay :
            [anchorDay.getUTCDay()];
        if (!allowedDays.includes(targetWeekday)) return false;
        const weeks = Math.floor(daysBetween(anchorDay, target) / 7);
        return weeks >= 0 && weeks % Math.max(1, rule.interval) === 0;
    }
    if (rule.freq === "MONTHLY") {
        if (target.getUTCDate() !== anchorDay.getUTCDate()) return false;
        const months = (target.getUTCFullYear() - anchorDay.getUTCFullYear()) * 12 +
            (target.getUTCMonth() - anchorDay.getUTCMonth());
        return months >= 0 && months % Math.max(1, rule.interval) === 0;
    }
    return false;
}
