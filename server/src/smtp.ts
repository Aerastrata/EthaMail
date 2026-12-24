import nodemailer from "nodemailer";
import type { MailAccount, OutgoingMessage } from "./types.js";

export async function sendMail(
  account: MailAccount,
  msg: OutgoingMessage,
): Promise<{ messageId: string }> {
  const transport = nodemailer.createTransport({
    host: account.smtpHost,
    port: account.smtpPort,
    secure: account.smtpSecure,
    auth: { user: account.user, pass: account.password },
  });

  const from = account.displayName
    ? { name: account.displayName, address: account.email }
    : account.email;

  const info = await transport.sendMail({
    from,
    to: msg.to,
    cc: msg.cc || undefined,
    bcc: msg.bcc || undefined,
    subject: msg.subject,
    text: msg.text || undefined,
    html: msg.html || undefined,
    inReplyTo: msg.inReplyTo || undefined,
    references: msg.references || undefined,
    attachments: msg.attachments?.map((a) => ({
      filename: a.filename,
      content: Buffer.from(a.content, "base64"),
      contentType: a.contentType || undefined,
    })),
  });

  return { messageId: info.messageId };
}

/** Validate SMTP credentials/connectivity without sending anything. */
export async function verifySmtp(account: MailAccount): Promise<void> {
  const transport = nodemailer.createTransport({
    host: account.smtpHost,
    port: account.smtpPort,
    secure: account.smtpSecure,
    auth: { user: account.user, pass: account.password },
  });
  await transport.verify();
}
