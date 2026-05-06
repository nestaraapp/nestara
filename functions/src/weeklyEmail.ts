import { readFileSync } from "fs";
import { createHmac, timingSafeEqual, randomBytes } from "crypto";
import { join } from "path";
import { Timestamp, getFirestore } from "firebase-admin/firestore";
import { onCall, onRequest, HttpsError } from "firebase-functions/v2/https";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { logger } from "firebase-functions/v2";
import Handlebars from "handlebars";
import { DateTime } from "luxon";
import { Resend } from "resend";

import { buildAgenda, AgendaContext } from "./agenda";

let cachedHtmlTemplate: HandlebarsTemplateDelegate | null = null;
let cachedTextTemplate: HandlebarsTemplateDelegate | null = null;

function loadTemplates(): {
    html: HandlebarsTemplateDelegate;
    text: HandlebarsTemplateDelegate;
    } {
    if (!cachedHtmlTemplate) {
        const htmlPath = join(__dirname, "templates", "weekly.html");
        cachedHtmlTemplate = Handlebars.compile(readFileSync(htmlPath, "utf-8"));
    }
    if (!cachedTextTemplate) {
        const textPath = join(__dirname, "templates", "weekly.txt");
        cachedTextTemplate = Handlebars.compile(readFileSync(textPath, "utf-8"));
    }
    return { html: cachedHtmlTemplate, text: cachedTextTemplate };
}

function unsubscribeSecret(): string {
    const secret = process.env.UNSUBSCRIBE_SECRET;
    if (!secret) throw new Error("UNSUBSCRIBE_SECRET not set");
    return secret;
}

function projectBaseUrl(): string {
    const project = process.env.GCLOUD_PROJECT ?? "nestara-3c198";
    return `https://us-central1-${project}.cloudfunctions.net`;
}

function makeUnsubscribeToken(familyId: string, memberId: string): string {
    const nonce = randomBytes(8).toString("hex");
    const payload = `${familyId}:${memberId}:${nonce}`;
    const sig = createHmac("sha256", unsubscribeSecret()).update(payload).digest("hex");
    return Buffer.from(`${payload}:${sig}`, "utf-8").toString("base64url");
}

function verifyUnsubscribeToken(token: string): { familyId: string; memberId: string } | null {
    let raw: string;
    try {
        raw = Buffer.from(token, "base64url").toString("utf-8");
    } catch {
        return null;
    }
    const parts = raw.split(":");
    if (parts.length !== 4) return null;
    const [familyId, memberId, nonce, sig] = parts;
    const expected = createHmac("sha256", unsubscribeSecret())
        .update(`${familyId}:${memberId}:${nonce}`).digest("hex");
    const sigBuf = Buffer.from(sig, "hex");
    const expBuf = Buffer.from(expected, "hex");
    if (sigBuf.length !== expBuf.length) return null;
    if (!timingSafeEqual(sigBuf, expBuf)) return null;
    return { familyId, memberId };
}

function buildUnsubscribeUrl(familyId: string, memberId: string): string {
    const token = makeUnsubscribeToken(familyId, memberId);
    return `${projectBaseUrl()}/manageEmailPrefs?token=${token}`;
}

function resendClient(): Resend {
    const key = process.env.RESEND_API_KEY;
    if (!key) throw new Error("RESEND_API_KEY not set");
    return new Resend(key);
}

function fromAddress(): string {
    const from = process.env.RESEND_FROM ?? "noreply@nestara-app.com";
    const name = process.env.RESEND_FROM_NAME ?? "Nestara";
    return `${name} <${from}>`;
}

// ---------------- generateAgendaPreview ----------------

interface PreviewRequest {
    memberId: string;
}

interface PreviewResponse {
    html: string;
}

export const generateAgendaPreview = onCall<PreviewRequest, Promise<PreviewResponse>>(
    { region: "us-central1" },
    async (request) => {
        if (!request.auth) {
            throw new HttpsError("unauthenticated", "Sign in first.");
        }
        const memberId = request.data?.memberId ?? request.auth.uid;
        if (memberId !== request.auth.uid) {
            throw new HttpsError("permission-denied", "You can only preview your own agenda.");
        }
        const db = getFirestore();
        const userSnap = await db.doc(`users/${request.auth.uid}`).get();
        const familyId = userSnap.data()?.currentFamilyId as string | undefined;
        if (!familyId) {
            throw new HttpsError("failed-precondition", "You're not in a circle yet.");
        }
        const memberSnap = await db.doc(`families/${familyId}/members/${memberId}`).get();
        const tz = memberSnap.data()?.emailPrefs?.timezone as string | undefined ?? "UTC";
        const now = DateTime.now().setZone(tz);
        const context = await buildAgenda({
            db,
            familyId,
            memberId,
            now,
            unsubscribeUrl: buildUnsubscribeUrl(familyId, memberId),
        });
        const { html } = loadTemplates();
        return { html: html(context) };
    },
);

// ---------------- weeklyEmailDispatcher ----------------

export const weeklyEmailDispatcher = onSchedule(
    { schedule: "0 * * * *", timeZone: "Etc/UTC", region: "us-central1" },
    async () => {
        const db = getFirestore();
        const families = await db.collection("families").get();
        let sentCount = 0;
        const utcNow = DateTime.utc();

        for (const familyDoc of families.docs) {
            const familyId = familyDoc.id;
            const membersSnap = await db.collection(`families/${familyId}/members`).get();

            for (const memberDoc of membersSnap.docs) {
                const memberId = memberDoc.id;
                const member = memberDoc.data();
                const prefs = (member.emailPrefs ?? {}) as Record<string, unknown>;
                if (prefs.enabled === false) continue;
                const dayOfWeek = (prefs.dayOfWeek as number | undefined) ?? 0;
                const timeOfDay = (prefs.timeOfDay as string | undefined) ?? "18:00";
                const timezone = (prefs.timezone as string | undefined) ?? "UTC";
                const targetHour = Number(timeOfDay.split(":")[0]);
                if (Number.isNaN(targetHour)) continue;

                const localNow = utcNow.setZone(timezone);
                if (!localNow.isValid) continue;
                const localWeekdayZeroSunday = localNow.weekday === 7 ? 0 : localNow.weekday;
                if (localWeekdayZeroSunday !== dayOfWeek) continue;
                if (localNow.hour !== targetHour) continue;

                const lastSent = (member.weeklyEmailLastSentAt as Timestamp | undefined)?.toDate();
                if (lastSent) {
                    const lastSentLocal = DateTime.fromJSDate(lastSent).setZone(timezone);
                    if (lastSentLocal.hasSame(localNow, "hour")) continue;
                }

                const userSnap = await db.doc(`users/${memberId}`).get();
                const recipient = userSnap.data()?.email as string | undefined;
                if (!recipient) {
                    logger.warn(`No email on record for member ${memberId}; skipping.`);
                    continue;
                }

                try {
                    const context = await buildAgenda({
                        db,
                        familyId,
                        memberId,
                        now: localNow,
                        unsubscribeUrl: buildUnsubscribeUrl(familyId, memberId),
                    });
                    await sendWeeklyMail(recipient, context);
                    await memberDoc.ref.update({
                        weeklyEmailLastSentAt: Timestamp.fromDate(localNow.toJSDate()),
                    });
                    sentCount += 1;
                } catch (err) {
                    logger.error(`Weekly send failed for ${familyId}/${memberId}`, err);
                }
            }
        }
        logger.info(`weeklyEmailDispatcher sent ${sentCount} messages`);
    },
);

async function sendWeeklyMail(to: string, context: AgendaContext): Promise<void> {
    const { html, text } = loadTemplates();
    const replyTo = process.env.RESEND_REPLY_TO;
    const subject = `Your Nestara week, ${context.name}`;
    const result = await resendClient().emails.send({
        from: fromAddress(),
        to: [to],
        subject,
        html: html(context),
        text: text(context),
        ...(replyTo ? { replyTo } : {}),
    });
    if (result.error) {
        throw new Error(`Resend error: ${result.error.message ?? String(result.error)}`);
    }
}

// ---------------- manageEmailPrefs (HTTP) ----------------

export const manageEmailPrefs = onRequest(
    { region: "us-central1", invoker: "public" },
    async (req, res) => {
        const token = (req.query.token as string | undefined) ?? "";
        const verified = verifyUnsubscribeToken(token);
        if (!verified) {
            res.status(400).send(simplePage(
                "Link not recognized",
                "This unsubscribe link looks tampered with or expired. Try again from a recent email.",
            ));
            return;
        }
        const db = getFirestore();
        const memberRef = db.doc(`families/${verified.familyId}/members/${verified.memberId}`);
        try {
            await memberRef.set(
                { emailPrefs: { enabled: false } },
                { merge: true },
            );
        } catch (err) {
            logger.error("manageEmailPrefs update failed", err);
            res.status(500).send(simplePage(
                "Couldn't update right now",
                "Something didn't quite work. Try again from your Nestara app.",
            ));
            return;
        }
        res.status(200).send(simplePage(
            "Weekly email turned off.",
            "We won't send you the weekly summary. You can turn it back on any time from the app.",
        ));
    },
);

function simplePage(title: string, body: string): string {
    return `<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Nestara</title>
<style>body{margin:0;background:#FAF6ED;color:#1F3247;font-family:Helvetica,Arial,sans-serif;}
.wrap{max-width:480px;margin:0 auto;padding:48px 24px;text-align:center;}
.brand{font-family:'Cormorant Garamond','Times New Roman',serif;font-weight:300;letter-spacing:6px;font-size:18px;margin-bottom:32px;}
.title{font-family:'Cormorant Garamond','Times New Roman',serif;font-weight:300;font-style:italic;font-size:24px;margin-bottom:12px;}
.body{font-size:14px;color:#6E7681;line-height:1.5;}
</style></head><body><div class="wrap"><div class="brand">N E S T A R A</div><div class="title">${escapeHtml(title)}</div><div class="body">${escapeHtml(body)}</div></div></body></html>`;
}

function escapeHtml(value: string): string {
    return value.replace(/[&<>"']/g, (char) => {
        switch (char) {
        case "&": return "&amp;";
        case "<": return "&lt;";
        case ">": return "&gt;";
        case "\"": return "&quot;";
        case "'": return "&#39;";
        default: return char;
        }
    });
}
