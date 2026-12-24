export interface MailAccount {
  /** Display email address, also the SMTP/IMAP username by default. */
  email: string;
  imapHost: string;
  imapPort: number;
  imapSecure: boolean;
  smtpHost: string;
  smtpPort: number;
  smtpSecure: boolean;
  /** Auth username; falls back to `email` if omitted by the client. */
  user: string;
  password: string;
  /** Optional friendly display name used in the From header. */
  displayName?: string;
}

export interface MailboxSummary {
  path: string;
  name: string;
  /** Semantic role if detectable: inbox, sent, drafts, trash, junk, archive. */
  role?: string;
  subscribed: boolean;
  messages?: number;
  unseen?: number;
}

export interface Address {
  name?: string;
  address?: string;
}

export interface MessageSummary {
  uid: number;
  seq: number;
  subject: string;
  from: Address[];
  to: Address[];
  date: string | null;
  flags: string[];
  seen: boolean;
  flagged: boolean;
  answered: boolean;
  hasAttachments: boolean;
  /** Short plaintext preview of the body. */
  preview: string;
  size: number;
}

export interface AttachmentMeta {
  filename: string;
  contentType: string;
  size: number;
  contentId?: string;
}

export interface MessageDetail extends MessageSummary {
  html: string | null;
  text: string | null;
  cc: Address[];
  bcc: Address[];
  replyTo: Address[];
  messageId?: string;
  attachments: AttachmentMeta[];
}

export interface OutgoingAttachment {
  filename: string;
  contentType?: string;
  /** Base64-encoded file bytes. */
  content: string;
}

export interface OutgoingMessage {
  to: string;
  cc?: string;
  bcc?: string;
  subject: string;
  text?: string;
  html?: string;
  inReplyTo?: string;
  references?: string;
  attachments?: OutgoingAttachment[];
}
