/**
 * Preset IMAP/SMTP settings for common providers so "put it in and it starts
 * receiving" is one click. Values are the standard published endpoints.
 */
export interface ProviderPreset {
  id: string;
  label: string;
  hint?: string;
  imapHost: string;
  imapPort: number;
  imapSecure: boolean;
  smtpHost: string;
  smtpPort: number;
  smtpSecure: boolean;
  /** True when the provider needs an app-specific password, not the login one. */
  appPassword?: boolean;
  domains?: string[];
}

export const PROVIDERS: ProviderPreset[] = [
  {
    id: "gmail",
    label: "Gmail",
    hint: "Requires an App Password (2FA on)",
    imapHost: "imap.gmail.com",
    imapPort: 993,
    imapSecure: true,
    smtpHost: "smtp.gmail.com",
    smtpPort: 465,
    smtpSecure: true,
    appPassword: true,
    domains: ["gmail.com", "googlemail.com"],
  },
  {
    id: "proton",
    label: "Proton Mail",
    hint: "Needs Proton Mail Bridge running locally",
    imapHost: "127.0.0.1",
    imapPort: 1143,
    imapSecure: false,
    smtpHost: "127.0.0.1",
    smtpPort: 1025,
    smtpSecure: false,
    appPassword: true,
    domains: ["proton.me", "protonmail.com", "pm.me"],
  },
  {
    id: "outlook",
    label: "Outlook / Hotmail",
    imapHost: "outlook.office365.com",
    imapPort: 993,
    imapSecure: true,
    smtpHost: "smtp.office365.com",
    smtpPort: 587,
    smtpSecure: false,
    domains: ["outlook.com", "hotmail.com", "live.com"],
  },
  {
    id: "icloud",
    label: "iCloud Mail",
    hint: "Requires an app-specific password",
    imapHost: "imap.mail.me.com",
    imapPort: 993,
    imapSecure: true,
    smtpHost: "smtp.mail.me.com",
    smtpPort: 587,
    smtpSecure: false,
    appPassword: true,
    domains: ["icloud.com", "me.com", "mac.com"],
  },
  {
    id: "yahoo",
    label: "Yahoo Mail",
    hint: "Requires an app password",
    imapHost: "imap.mail.yahoo.com",
    imapPort: 993,
    imapSecure: true,
    smtpHost: "smtp.mail.yahoo.com",
    smtpPort: 465,
    smtpSecure: true,
    appPassword: true,
    domains: ["yahoo.com", "ymail.com"],
  },
  {
    id: "fastmail",
    label: "Fastmail",
    hint: "Requires an app password",
    imapHost: "imap.fastmail.com",
    imapPort: 993,
    imapSecure: true,
    smtpHost: "smtp.fastmail.com",
    smtpPort: 465,
    smtpSecure: true,
    appPassword: true,
    domains: ["fastmail.com", "fastmail.fm"],
  },
];

export function presetForEmail(email: string): ProviderPreset | undefined {
  const domain = email.split("@")[1]?.toLowerCase();
  if (!domain) return undefined;
  return PROVIDERS.find((p) => p.domains?.includes(domain));
}
