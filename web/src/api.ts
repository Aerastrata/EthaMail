import type {
  MailboxSummary,
  MessageDetail,
  MessageSummary,
  SessionInfo,
} from "./types";

export interface ConnectPayload {
  email: string;
  displayName?: string;
  imapHost: string;
  imapPort: number;
  imapSecure: boolean;
  smtpHost: string;
  smtpPort: number;
  smtpSecure: boolean;
  user?: string;
  password: string;
  verifySmtp?: boolean;
}

/** Server settings without the password — safe to keep for pre-filling the form. */
export type SavedServer = Omit<ConnectPayload, "password" | "verifySmtp">;

const TOKEN_KEY = "ethamail.token";
// Full credentials kept on THIS DEVICE to stay signed in across reloads and
// server restarts. Cleared on explicit sign-out.
const REMEMBER_KEY = "ethamail.remember";
// Non-secret server settings, kept even after sign-out to pre-fill the form.
const SERVER_KEY = "ethamail.server";

export function getToken(): string | null {
  return localStorage.getItem(TOKEN_KEY);
}
export function setToken(token: string | null): void {
  if (token) localStorage.setItem(TOKEN_KEY, token);
  else localStorage.removeItem(TOKEN_KEY);
}

export function getRemembered(): ConnectPayload | null {
  try {
    const s = localStorage.getItem(REMEMBER_KEY);
    return s ? (JSON.parse(s) as ConnectPayload) : null;
  } catch {
    return null;
  }
}
export function setRemembered(p: ConnectPayload | null): void {
  if (p) localStorage.setItem(REMEMBER_KEY, JSON.stringify(p));
  else localStorage.removeItem(REMEMBER_KEY);
}

export function getSavedServer(): SavedServer | null {
  try {
    const s = localStorage.getItem(SERVER_KEY);
    return s ? (JSON.parse(s) as SavedServer) : null;
  } catch {
    return null;
  }
}
export function setSavedServer(s: SavedServer): void {
  localStorage.setItem(SERVER_KEY, JSON.stringify(s));
}

/** Persist everything needed to silently sign back in later. */
export function rememberLogin(payload: ConnectPayload): void {
  setRemembered(payload);
  const { password: _pw, verifySmtp: _v, ...server } = payload;
  setSavedServer(server);
}

export class ApiError extends Error {
  detail?: string;
  status: number;
  constructor(message: string, status: number, detail?: string) {
    super(message);
    this.status = status;
    this.detail = detail;
  }
}

/**
 * Silently re-establish a session from remembered credentials (e.g. after the
 * server restarted and dropped its in-memory session). De-duped so concurrent
 * 401s trigger a single reconnect. Uses a raw fetch to avoid recursion.
 */
let reconnecting: Promise<boolean> | null = null;
async function tryReconnect(): Promise<boolean> {
  const remember = getRemembered();
  if (!remember) return false;
  if (!reconnecting) {
    reconnecting = (async () => {
      try {
        const res = await fetch("/api/connect", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify(remember),
        });
        if (!res.ok) {
          // Credentials no longer valid — stop trying so the user is prompted.
          setRemembered(null);
          return false;
        }
        const j = (await res.json()) as SessionInfo;
        if (j.token) {
          setToken(j.token);
          return true;
        }
        return false;
      } catch {
        return false;
      }
    })();
  }
  const ok = await reconnecting.finally(() => {
    reconnecting = null;
  });
  return ok;
}

async function req<T>(path: string, init: RequestInit = {}, retried = false): Promise<T> {
  const token = getToken();
  const res = await fetch(`/api${path}`, {
    ...init,
    headers: {
      "Content-Type": "application/json",
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
      ...(init.headers || {}),
    },
  });

  // Session dropped (e.g. server restart): reconnect from saved creds and retry.
  if (res.status === 401 && !retried && path !== "/connect" && getRemembered()) {
    if (await tryReconnect()) return req<T>(path, init, true);
  }

  if (!res.ok) {
    let body: { error?: string; detail?: string } = {};
    try {
      body = await res.json();
    } catch {
      /* non-json */
    }
    throw new ApiError(body.error || `Request failed (${res.status})`, res.status, body.detail);
  }
  return res.json() as Promise<T>;
}

export const api = {
  connect: (payload: ConnectPayload) =>
    req<SessionInfo>("/connect", { method: "POST", body: JSON.stringify(payload) }),

  logout: () => req<{ ok: true }>("/logout", { method: "POST" }).catch(() => ({ ok: true })),

  me: () => req<{ email: string; displayName?: string }>("/me"),

  mailboxes: () => req<{ mailboxes: MailboxSummary[] }>("/mailboxes"),

  messages: (mailbox: string, page = 0) =>
    req<{ messages: MessageSummary[]; total: number }>(
      `/messages?mailbox=${encodeURIComponent(mailbox)}&page=${page}`,
    ),

  search: (mailbox: string, query: string) =>
    req<{ messages: MessageSummary[]; total: number }>(
      `/search?mailbox=${encodeURIComponent(mailbox)}&q=${encodeURIComponent(query)}`,
    ),

  /** Download an attachment as a Blob (auth travels in the header). */
  downloadAttachment: async (uid: number, mailbox: string, index: number, filename: string) => {
    const token = getToken();
    const res = await fetch(
      `/api/messages/${uid}/attachments/${index}?mailbox=${encodeURIComponent(mailbox)}`,
      { headers: token ? { Authorization: `Bearer ${token}` } : {} },
    );
    if (!res.ok) throw new ApiError("Failed to download attachment.", res.status);
    const blob = await res.blob();
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = filename;
    document.body.appendChild(a);
    a.click();
    a.remove();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
  },

  message: (uid: number, mailbox: string) =>
    req<MessageDetail>(`/messages/${uid}?mailbox=${encodeURIComponent(mailbox)}`),

  flag: (uid: number, mailbox: string, flag: string, add: boolean) =>
    req<{ ok: true }>(`/messages/${uid}/flag`, {
      method: "POST",
      body: JSON.stringify({ mailbox, flag, add }),
    }),

  move: (uid: number, mailbox: string, target: string) =>
    req<{ ok: true }>(`/messages/${uid}/move`, {
      method: "POST",
      body: JSON.stringify({ mailbox, target }),
    }),

  send: (msg: {
    to: string;
    cc?: string;
    bcc?: string;
    subject: string;
    text?: string;
    html?: string;
    inReplyTo?: string;
    references?: string;
    attachments?: { filename: string; contentType?: string; content: string }[];
  }) => req<{ ok: true; messageId: string }>("/send", { method: "POST", body: JSON.stringify(msg) }),
};
