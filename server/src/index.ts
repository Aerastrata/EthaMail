import { existsSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import Fastify from "fastify";
import cors from "@fastify/cors";
import fastifyStatic from "@fastify/static";
import { sessions } from "./sessions.js";
import {
  getAttachment,
  getMessage,
  listMailboxes,
  listMessages,
  moveMessage,
  searchMessages,
  setFlag,
  verify,
} from "./imap.js";
import { brandDomain, logoFor } from "./logos.js";
import { storageUsed } from "./imap.js";
import { sendMail, verifySmtp } from "./smtp.js";
import type { MailAccount, OutgoingMessage } from "./types.js";

// Outgoing attachments arrive base64-encoded in the JSON body; the web client
// allows up to 20 MB per file, so the 1 MB default would reject most of them.
const app = Fastify({ logger: { level: "info" }, bodyLimit: 50 * 1024 * 1024 });

await app.register(cors, { origin: true });

/** Pull the MailAccount for the request's bearer token, or reply 401. */
function requireAccount(
  req: { headers: Record<string, unknown> },
  reply: { code: (n: number) => { send: (b: unknown) => void } },
): MailAccount | null {
  const auth = String(req.headers["authorization"] || "");
  const token = auth.startsWith("Bearer ") ? auth.slice(7) : undefined;
  const account = sessions.get(token);
  if (!account) {
    reply.code(401).send({ error: "Not connected. Please sign in again." });
    return null;
  }
  return account;
}

/** Header-safe Content-Disposition: ASCII fallback plus RFC 5987 UTF-8 name. */
function contentDisposition(filename: string): string {
  const ascii = filename.replace(/[^\x20-\x7e]/g, "_").replace(/["\\]/g, "");
  const utf8 = encodeURIComponent(filename).replace(/['()*]/g, (ch) =>
    "%" + ch.charCodeAt(0).toString(16).toUpperCase(),
  );
  return `attachment; filename="${ascii}"; filename*=UTF-8''${utf8}`;
}

app.get("/api/health", async () => ({ ok: true, service: "ethamail", version: "0.1.0" }));

interface ConnectBody {
  email: string;
  displayName?: string;
  imapHost: string;
  imapPort?: number;
  imapSecure?: boolean;
  smtpHost: string;
  smtpPort?: number;
  smtpSecure?: boolean;
  user?: string;
  password: string;
  verifySmtp?: boolean;
}

app.post("/api/connect", async (req, reply) => {
  const b = req.body as ConnectBody;
  if (!b?.email || !b?.imapHost || !b?.smtpHost || !b?.password) {
    return reply
      .code(400)
      .send({ error: "email, imapHost, smtpHost and password are required." });
  }

  const account: MailAccount = {
    email: b.email,
    displayName: b.displayName,
    imapHost: b.imapHost,
    imapPort: b.imapPort ?? 993,
    imapSecure: b.imapSecure ?? true,
    smtpHost: b.smtpHost,
    smtpPort: b.smtpPort ?? 465,
    smtpSecure: b.smtpSecure ?? (b.smtpPort ?? 465) === 465,
    user: b.user || b.email,
    password: b.password,
  };

  try {
    await verify(account);
  } catch (err) {
    return reply.code(502).send({
      error: "Could not sign in to IMAP. Check the host, port and credentials.",
      detail: (err as Error).message,
    });
  }

  if (b.verifySmtp) {
    try {
      await verifySmtp(account);
    } catch (err) {
      return reply.code(502).send({
        error: "IMAP works, but SMTP sign-in failed. Check the SMTP settings.",
        detail: (err as Error).message,
      });
    }
  }

  const token = sessions.create(account);
  return {
    token,
    account: { email: account.email, displayName: account.displayName },
  };
});

app.post("/api/logout", async (req, reply) => {
  const auth = String(req.headers["authorization"] || "");
  const token = auth.startsWith("Bearer ") ? auth.slice(7) : undefined;
  sessions.destroy(token);
  reply.send({ ok: true });
});

// Storage the account uses, cached for a few minutes per account since
// counting a large mailbox takes a while.
const usageCache = new WeakMap<object, { at: number; value: Promise<{ used: number; source: string }> }>();
app.get("/api/usage", async (req, reply) => {
  const account = requireAccount(req, reply);
  if (!account) return;
  const hit = usageCache.get(account);
  if (!hit || Date.now() - hit.at > 10 * 60 * 1000) {
    const value = storageUsed(account);
    usageCache.set(account, { at: Date.now(), value });
    value.catch(() => usageCache.delete(account));
  }
  try {
    return await usageCache.get(account)!.value;
  } catch (err) {
    return reply.code(502).send({ error: "Couldn't measure storage.", detail: (err as Error).message });
  }
});

// The company logo for a sender's address domain, or 204 when there is none
// (personal mail providers, or a site with no usable icon).
app.get("/api/logo", async (req, reply) => {
  const account = requireAccount(req, reply);
  if (!account) return;
  const q = req.query as { domain?: string };
  const domain = brandDomain(String(q.domain || "").slice(0, 253));
  const own = brandDomain(account.email.split("@").pop() || "");
  const logo = domain && domain !== own ? await logoFor(domain) : null;
  reply.header("cache-control", "private, max-age=86400");
  if (!logo) return reply.code(204).send();
  return reply.type(logo.type).send(logo.data);
});

app.get("/api/me", async (req, reply) => {
  const account = requireAccount(req, reply);
  if (!account) return;
  return { email: account.email, displayName: account.displayName };
});

app.get("/api/mailboxes", async (req, reply) => {
  const account = requireAccount(req, reply);
  if (!account) return;
  try {
    return { mailboxes: await listMailboxes(account) };
  } catch (err) {
    return reply.code(502).send({ error: "Failed to list folders.", detail: (err as Error).message });
  }
});

app.get("/api/messages", async (req, reply) => {
  const account = requireAccount(req, reply);
  if (!account) return;
  const q = req.query as { mailbox?: string; page?: string };
  const mailbox = q.mailbox || "INBOX";
  const page = Math.max(0, parseInt(q.page || "0", 10) || 0);
  try {
    return await listMessages(account, mailbox, page);
  } catch (err) {
    return reply.code(502).send({ error: "Failed to load messages.", detail: (err as Error).message });
  }
});

app.get("/api/search", async (req, reply) => {
  const account = requireAccount(req, reply);
  if (!account) return;
  const q = req.query as { mailbox?: string; q?: string };
  const query = (q.q || "").trim();
  if (!query) return { messages: [], total: 0 };
  try {
    return await searchMessages(account, q.mailbox || "INBOX", query);
  } catch (err) {
    return reply.code(502).send({ error: "Search failed.", detail: (err as Error).message });
  }
});

app.get("/api/messages/:uid/attachments/:index", async (req, reply) => {
  const account = requireAccount(req, reply);
  if (!account) return;
  const { uid, index } = req.params as { uid: string; index: string };
  const q = req.query as { mailbox?: string };
  try {
    const att = await getAttachment(
      account,
      q.mailbox || "INBOX",
      parseInt(uid, 10),
      parseInt(index, 10),
    );
    if (!att) return reply.code(404).send({ error: "Attachment not found." });
    return reply
      .header("Content-Type", att.contentType)
      .header("Content-Disposition", contentDisposition(att.filename))
      .send(att.content);
  } catch (err) {
    return reply.code(502).send({ error: "Failed to download attachment.", detail: (err as Error).message });
  }
});

app.get("/api/messages/:uid", async (req, reply) => {
  const account = requireAccount(req, reply);
  if (!account) return;
  const { uid } = req.params as { uid: string };
  const q = req.query as { mailbox?: string };
  const mailbox = q.mailbox || "INBOX";
  try {
    const msg = await getMessage(account, mailbox, parseInt(uid, 10));
    if (!msg) return reply.code(404).send({ error: "Message not found." });
    return msg;
  } catch (err) {
    return reply.code(502).send({ error: "Failed to open message.", detail: (err as Error).message });
  }
});

app.post("/api/messages/:uid/flag", async (req, reply) => {
  const account = requireAccount(req, reply);
  if (!account) return;
  const { uid } = req.params as { uid: string };
  const b = req.body as { mailbox?: string; flag: string; add: boolean };
  try {
    await setFlag(account, b.mailbox || "INBOX", parseInt(uid, 10), b.flag, b.add);
    return { ok: true };
  } catch (err) {
    return reply.code(502).send({ error: "Failed to update message.", detail: (err as Error).message });
  }
});

app.post("/api/messages/:uid/move", async (req, reply) => {
  const account = requireAccount(req, reply);
  if (!account) return;
  const { uid } = req.params as { uid: string };
  const b = req.body as { mailbox?: string; target: string };
  try {
    await moveMessage(account, b.mailbox || "INBOX", parseInt(uid, 10), b.target);
    return { ok: true };
  } catch (err) {
    return reply.code(502).send({ error: "Failed to move message.", detail: (err as Error).message });
  }
});

app.post("/api/send", async (req, reply) => {
  const account = requireAccount(req, reply);
  if (!account) return;
  const b = req.body as OutgoingMessage;
  if (!b?.to || !b?.subject) {
    return reply.code(400).send({ error: "A recipient and subject are required." });
  }
  try {
    const result = await sendMail(account, b);
    return { ok: true, ...result };
  } catch (err) {
    return reply.code(502).send({ error: "Failed to send message.", detail: (err as Error).message });
  }
});

// In production, serve the built web app from this same server so the whole
// thing runs on one origin, reachable over the network. The dev flow (Vite on
// :5173 proxying /api) is unaffected — this only activates when web/dist exists.
const __dirname = dirname(fileURLToPath(import.meta.url));
// Prefer the Flutter website (app/build/web); fall back to the older React
// build (web/dist) if the Flutter one hasn't been built.
const webDist =
  process.env.WEB_DIST ||
  [join(__dirname, "../../app/build/web"), join(__dirname, "../../web/dist")].find((d) =>
    existsSync(join(d, "index.html")),
  ) ||
  join(__dirname, "../../app/build/web");

if (existsSync(join(webDist, "index.html"))) {
  // wildcard:true serves whatever is on disk per-request (no stale startup glob),
  // so rebuilding the web bundle is picked up without restarting the server.
  await app.register(fastifyStatic, { root: webDist, wildcard: true });

  // SPA fallback: any non-API GET that isn't a real file returns index.html.
  app.setNotFoundHandler((req, reply) => {
    if (req.method === "GET" && !req.url.startsWith("/api")) {
      return reply.type("text/html").sendFile("index.html");
    }
    return reply.code(404).send({ error: "Not found" });
  });
  app.log.info(`Serving web build from ${webDist}`);
} else {
  app.log.warn(
    `No web build at ${webDist} — API-only. Run "npm run build" to serve the app here.`,
  );
}

const port = Number(process.env.PORT || 4000);
app
  .listen({ port, host: "0.0.0.0" })
  .then(() => app.log.info(`EthaMail API listening on :${port}`))
  .catch((err) => {
    app.log.error(err);
    process.exit(1);
  });
