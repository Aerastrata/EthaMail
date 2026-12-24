import { ImapFlow, type MailboxObject } from "imapflow";
import { simpleParser } from "mailparser";
import type {
  Address,
  AttachmentMeta,
  MailAccount,
  MailboxSummary,
  MessageDetail,
  MessageSummary,
} from "./types.js";

function client(account: MailAccount): ImapFlow {
  const c = new ImapFlow({
    host: account.imapHost,
    port: account.imapPort,
    secure: account.imapSecure,
    auth: { user: account.user, pass: account.password },
    logger: false,
    // Give servers a moment; some public IMAPs are slow to greet.
    greetingTimeout: 15000,
    socketTimeout: 60000,
  });
  // ImapFlow is an EventEmitter: an unhandled "error" event (e.g. a socket
  // timeout or reset) would crash the whole server process. Failures still
  // surface as rejected promises from the calls themselves.
  c.on("error", () => {});
  return c;
}

/**
 * One long-lived IMAP connection per signed-in account. Logging in (TLS +
 * AUTH) costs a second or more on many servers, so reusing the connection is
 * what makes opening messages feel instant. Commands run one at a time on it
 * (IMAP's selected mailbox is connection state), and it is closed after a few
 * idle minutes or reopened if the server drops it.
 */
interface Pooled {
  client: ImapFlow | null;
  connecting: Promise<ImapFlow> | null;
  queue: Promise<unknown>;
  idle?: NodeJS.Timeout;
}

const IDLE_MS = 5 * 60 * 1000;
const pool = new Map<MailAccount, Pooled>();

function entry(account: MailAccount): Pooled {
  let p = pool.get(account);
  if (!p) {
    p = { client: null, connecting: null, queue: Promise.resolve() };
    pool.set(account, p);
  }
  return p;
}

async function connected(p: Pooled, account: MailAccount): Promise<ImapFlow> {
  if (p.client && p.client.usable) return p.client;
  p.client = null;
  if (!p.connecting) {
    const c = client(account);
    c.on("close", () => {
      if (p.client === c) p.client = null;
    });
    p.connecting = c
      .connect()
      .then(() => {
        p.client = c;
        return c;
      })
      .finally(() => {
        p.connecting = null;
      });
  }
  return p.connecting;
}

/** Drop and log out an account's pooled connection (sign-out / expiry). */
export function release(account: MailAccount): void {
  const p = pool.get(account);
  if (!p) return;
  pool.delete(account);
  if (p.idle) clearTimeout(p.idle);
  const c = p.client;
  p.client = null;
  c?.logout().catch(() => c.close());
}

/** Run `fn` on the account's pooled connection, serialized with other calls. */
async function withClient<T>(
  account: MailAccount,
  fn: (c: ImapFlow) => Promise<T>,
): Promise<T> {
  const p = entry(account);
  const run = async (): Promise<T> => {
    if (p.idle) clearTimeout(p.idle);
    try {
      let c = await connected(p, account);
      try {
        return await fn(c);
      } catch (e) {
        // A dropped connection surfaces as an error mid-command: reconnect
        // once and retry. Real IMAP errors (bad mailbox etc.) are rethrown.
        if (c.usable) throw e;
        p.client = null;
        c = await connected(p, account);
        return await fn(c);
      }
    } finally {
      p.idle = setTimeout(() => {
        if (pool.get(account) === p) release(account);
      }, IDLE_MS);
      p.idle.unref();
    }
  };
  const result = p.queue.then(run, run);
  p.queue = result.catch(() => {});
  return result;
}

/** Select `mailbox` unless it's already the selected one. */
async function select(c: ImapFlow, mailbox: string): Promise<void> {
  if (c.mailbox && c.mailbox.path === mailbox) return;
  await c.mailboxOpen(mailbox);
}

/** A throwaway connection, for checking credentials before a session exists. */
async function once<T>(account: MailAccount, fn: (c: ImapFlow) => Promise<T>): Promise<T> {
  const c = client(account);
  await c.connect();
  try {
    return await fn(c);
  } finally {
    c.logout().catch(() => c.close());
  }
}

/** Verify credentials by opening a connection and listing INBOX status. */
export async function verify(account: MailAccount): Promise<void> {
  await once(account, async () => {
    /* connect() succeeding is the verification */
  });
}

function roleFromSpecialUse(specialUse?: string, path?: string): string | undefined {
  if (path && path.toUpperCase() === "INBOX") return "inbox";
  switch (specialUse) {
    case "\\Sent":
      return "sent";
    case "\\Drafts":
      return "drafts";
    case "\\Trash":
      return "trash";
    case "\\Junk":
      return "junk";
    case "\\Archive":
      return "archive";
    case "\\All":
      return "all";
    case "\\Flagged":
      return "flagged";
    default:
      return undefined;
  }
}

export async function listMailboxes(account: MailAccount): Promise<MailboxSummary[]> {
  return withClient(account, async (c) => {
    const list = await c.list();
    return list.map((m) => ({
      path: m.path,
      name: m.name,
      role: roleFromSpecialUse(m.specialUse, m.path),
      subscribed: m.subscribed !== false,
    }));
  });
}

function toAddresses(list?: { name?: string; address?: string }[]): Address[] {
  if (!list) return [];
  return list.map((a) => ({ name: a.name || undefined, address: a.address || undefined }));
}

function structureHasAttachment(node: any): boolean {
  if (!node) return false;
  const disp = (node.disposition || "").toLowerCase();
  if (disp === "attachment") return true;
  if (node.dispositionParameters?.filename || node.parameters?.name) {
    // Inline files with a name still count as attachments for the UI badge,
    // unless it's an inline image referenced by cid (common in newsletters).
    if (disp !== "inline") return true;
  }
  if (Array.isArray(node.childNodes)) {
    return node.childNodes.some(structureHasAttachment);
  }
  return false;
}

const PAGE = 50;

export async function listMessages(
  account: MailAccount,
  mailbox: string,
  page = 0,
): Promise<{ messages: MessageSummary[]; total: number }> {
  return withClient(account, async (c) => {
    const mbox = (await c.mailboxOpen(mailbox)) as MailboxObject;
    const total = mbox.exists;
    if (total === 0) return { messages: [], total: 0 };

    const end = total - page * PAGE;
    const start = Math.max(1, end - PAGE + 1);
    if (end < 1) return { messages: [], total };

    const messages: MessageSummary[] = [];
    for await (const msg of c.fetch(
      `${start}:${end}`,
      { envelope: true, flags: true, size: true, bodyStructure: true },
    )) {
      const flags = msg.flags ? Array.from(msg.flags) : [];
      const env = msg.envelope;
      messages.push({
        uid: msg.uid,
        seq: msg.seq,
        subject: env?.subject || "(no subject)",
        from: toAddresses(env?.from),
        to: toAddresses(env?.to),
        date: env?.date ? new Date(env.date).toISOString() : null,
        flags,
        seen: flags.includes("\\Seen"),
        flagged: flags.includes("\\Flagged"),
        answered: flags.includes("\\Answered"),
        hasAttachments: structureHasAttachment(msg.bodyStructure),
        preview: "",
        size: msg.size || 0,
      });
    }
    // Newest first.
    messages.sort((a, b) => b.seq - a.seq);
    return { messages, total };
  });
}

export async function getMessage(
  account: MailAccount,
  mailbox: string,
  uid: number,
): Promise<MessageDetail | null> {
  return withClient(account, async (c) => {
    await select(c, mailbox);
    const msg = await c.fetchOne(
      String(uid),
      { source: true, flags: true, envelope: true, size: true },
      { uid: true },
    );
    if (!msg || !msg.source) return null;

    const parsed = await simpleParser(msg.source);
    const flags = msg.flags ? Array.from(msg.flags) : [];
    const env = msg.envelope;

    const attachments: AttachmentMeta[] = (parsed.attachments || []).map((a) => ({
      filename: a.filename || "attachment",
      contentType: a.contentType || "application/octet-stream",
      size: a.size || 0,
      contentId: a.contentId || undefined,
    }));

    return {
      uid,
      seq: msg.seq,
      subject: env?.subject || parsed.subject || "(no subject)",
      from: toAddresses(env?.from),
      to: toAddresses(env?.to),
      cc: toAddresses(env?.cc),
      bcc: toAddresses(env?.bcc),
      replyTo: parsed.replyTo
        ? parsed.replyTo.value.map((v) => ({ name: v.name || undefined, address: v.address }))
        : [],
      messageId: parsed.messageId || env?.messageId || undefined,
      date: env?.date ? new Date(env.date).toISOString() : null,
      flags,
      seen: flags.includes("\\Seen"),
      flagged: flags.includes("\\Flagged"),
      answered: flags.includes("\\Answered"),
      hasAttachments: attachments.length > 0,
      preview: parsed.text?.slice(0, 200) || "",
      size: msg.size || 0,
      html: typeof parsed.html === "string" ? parsed.html : null,
      text: parsed.text || null,
      attachments,
    };
  });
}

export async function getAttachment(
  account: MailAccount,
  mailbox: string,
  uid: number,
  index: number,
): Promise<{ filename: string; contentType: string; content: Buffer } | null> {
  return withClient(account, async (c) => {
    await select(c, mailbox);
    const msg = await c.fetchOne(String(uid), { source: true }, { uid: true });
    if (!msg || !msg.source) return null;
    const parsed = await simpleParser(msg.source);
    const att = (parsed.attachments || [])[index];
    if (!att) return null;
    return {
      filename: att.filename || `attachment-${index}`,
      contentType: att.contentType || "application/octet-stream",
      content: att.content as Buffer,
    };
  });
}

export async function searchMessages(
  account: MailAccount,
  mailbox: string,
  query: string,
  limit = 100,
): Promise<{ messages: MessageSummary[]; total: number }> {
  return withClient(account, async (c) => {
    await select(c, mailbox);
    // IMAP TEXT search covers headers + body. Fall back gracefully if the
    // server rejects the criteria.
    let uids: number[] = [];
    try {
      const found = await c.search({ or: [{ subject: query }, { from: query }, { to: query }, { body: query }] }, { uid: true });
      uids = Array.isArray(found) ? found : [];
    } catch {
      uids = [];
    }
    if (uids.length === 0) return { messages: [], total: 0 };

    // Newest first, cap the number we hydrate.
    uids.sort((a, b) => b - a);
    const slice = uids.slice(0, limit);

    const messages: MessageSummary[] = [];
    for await (const msg of c.fetch(
      slice.join(","),
      { uid: true, envelope: true, flags: true, size: true, bodyStructure: true },
      { uid: true }, // the range is UIDs, not sequence numbers
    )) {
      const flags = msg.flags ? Array.from(msg.flags) : [];
      const env = msg.envelope;
      messages.push({
        uid: msg.uid,
        seq: msg.seq,
        subject: env?.subject || "(no subject)",
        from: toAddresses(env?.from),
        to: toAddresses(env?.to),
        date: env?.date ? new Date(env.date).toISOString() : null,
        flags,
        seen: flags.includes("\\Seen"),
        flagged: flags.includes("\\Flagged"),
        answered: flags.includes("\\Answered"),
        hasAttachments: structureHasAttachment(msg.bodyStructure),
        preview: "",
        size: msg.size || 0,
      });
    }
    messages.sort((a, b) => b.uid - a.uid);
    return { messages, total: uids.length };
  });
}

export async function setFlag(
  account: MailAccount,
  mailbox: string,
  uid: number,
  flag: string,
  add: boolean,
): Promise<void> {
  await withClient(account, async (c) => {
    await select(c, mailbox);
    if (add) {
      await c.messageFlagsAdd(String(uid), [flag], { uid: true });
    } else {
      await c.messageFlagsRemove(String(uid), [flag], { uid: true });
    }
  });
}

export async function moveMessage(
  account: MailAccount,
  mailbox: string,
  uid: number,
  target: string,
): Promise<void> {
  await withClient(account, async (c) => {
    await select(c, mailbox);
    await c.messageMove(String(uid), target, { uid: true });
  });
}

/**
 * Bytes the mailbox uses. Prefers the server's own figure (IMAP QUOTA);
 * otherwise adds up every message's size, skipping folders that only show
 * messages stored elsewhere (All Mail, Starred, labels) so nothing counts
 * twice. Runs on its own connection so it never holds up opening mail.
 */
export async function storageUsed(
  account: MailAccount,
): Promise<{ used: number; source: "quota" | "count" }> {
  return once(account, async (c) => {
    try {
      const q = await c.getQuota("INBOX");
      if (q && q.storage && typeof q.storage.used === "number") {
        return { used: q.storage.used, source: "quota" as const };
      }
    } catch {
      /* no QUOTA support: count instead */
    }
    let used = 0;
    for (const m of await c.list()) {
      const flags = m.flags ? Array.from(m.flags as Set<string>) : [];
      if (flags.some((f) => /^\\(noselect|nonexistent)$/i.test(f))) continue;
      const role = roleFromSpecialUse(m.specialUse, m.path);
      if (role === "all" || role === "flagged") continue;
      if (/^labels?([/.]|$)/i.test(m.path)) continue;
      try {
        const box = (await c.mailboxOpen(m.path, { readOnly: true })) as MailboxObject;
        if (!box.exists) continue;
        for await (const msg of c.fetch("1:*", { size: true })) used += msg.size || 0;
      } catch {
        /* unreadable folder: skip */
      }
    }
    return { used, source: "count" as const };
  });
}
