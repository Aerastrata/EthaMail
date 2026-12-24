import { randomBytes } from "node:crypto";
import { release } from "./imap.js";
import type { MailAccount } from "./types.js";

interface Session {
  token: string;
  account: MailAccount;
  createdAt: number;
  lastSeen: number;
}

/**
 * In-memory session store. Credentials never touch disk — they live only for
 * the lifetime of the process and are dropped on logout or idle expiry.
 */
class SessionStore {
  private sessions = new Map<string, Session>();
  private readonly ttlMs = 1000 * 60 * 60 * 8; // 8h idle expiry

  constructor() {
    setInterval(() => this.sweep(), 1000 * 60 * 10).unref();
  }

  create(account: MailAccount): string {
    const token = randomBytes(32).toString("base64url");
    const now = Date.now();
    this.sessions.set(token, { token, account, createdAt: now, lastSeen: now });
    return token;
  }

  get(token: string | undefined): MailAccount | null {
    if (!token) return null;
    const s = this.sessions.get(token);
    if (!s) return null;
    if (Date.now() - s.lastSeen > this.ttlMs) {
      this.sessions.delete(token);
      release(s.account);
      return null;
    }
    s.lastSeen = Date.now();
    return s.account;
  }

  destroy(token: string | undefined): void {
    const s = token ? this.sessions.get(token) : undefined;
    if (!s) return;
    this.sessions.delete(s.token);
    release(s.account);
  }

  private sweep(): void {
    const now = Date.now();
    for (const [token, s] of this.sessions) {
      if (now - s.lastSeen > this.ttlMs) {
        this.sessions.delete(token);
        release(s.account);
      }
    }
  }
}

export const sessions = new SessionStore();
