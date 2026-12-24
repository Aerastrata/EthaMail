export interface Address {
  name?: string;
  address?: string;
}

export interface MailboxSummary {
  path: string;
  name: string;
  role?: string;
  subscribed: boolean;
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

export interface SessionInfo {
  token: string;
  account: { email: string; displayName?: string };
}
