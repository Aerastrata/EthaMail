/// Preset IMAP/SMTP settings for common providers (same as the web client).
class ProviderPreset {
  final String id, label, imapHost, smtpHost;
  final String? hint;
  final int imapPort, smtpPort;
  final bool imapSecure, smtpSecure;
  final List<String> domains;
  const ProviderPreset({
    required this.id,
    required this.label,
    this.hint,
    required this.imapHost,
    required this.imapPort,
    required this.imapSecure,
    required this.smtpHost,
    required this.smtpPort,
    required this.smtpSecure,
    this.domains = const [],
  });
}

const providers = <ProviderPreset>[
  ProviderPreset(
    id: 'gmail',
    label: 'Gmail',
    hint: 'Requires an App Password (2FA on)',
    imapHost: 'imap.gmail.com',
    imapPort: 993,
    imapSecure: true,
    smtpHost: 'smtp.gmail.com',
    smtpPort: 465,
    smtpSecure: true,
    domains: ['gmail.com', 'googlemail.com'],
  ),
  ProviderPreset(
    id: 'proton',
    label: 'Proton Mail',
    hint: 'Needs Proton Mail Bridge running',
    imapHost: '127.0.0.1',
    imapPort: 1143,
    imapSecure: false,
    smtpHost: '127.0.0.1',
    smtpPort: 1025,
    smtpSecure: false,
    domains: ['proton.me', 'protonmail.com', 'pm.me'],
  ),
  ProviderPreset(
    id: 'outlook',
    label: 'Outlook / Hotmail',
    imapHost: 'outlook.office365.com',
    imapPort: 993,
    imapSecure: true,
    smtpHost: 'smtp.office365.com',
    smtpPort: 587,
    smtpSecure: false,
    domains: ['outlook.com', 'hotmail.com', 'live.com'],
  ),
  ProviderPreset(
    id: 'icloud',
    label: 'iCloud Mail',
    hint: 'Requires an app-specific password',
    imapHost: 'imap.mail.me.com',
    imapPort: 993,
    imapSecure: true,
    smtpHost: 'smtp.mail.me.com',
    smtpPort: 587,
    smtpSecure: false,
    domains: ['icloud.com', 'me.com', 'mac.com'],
  ),
  ProviderPreset(
    id: 'yahoo',
    label: 'Yahoo Mail',
    hint: 'Requires an app password',
    imapHost: 'imap.mail.yahoo.com',
    imapPort: 993,
    imapSecure: true,
    smtpHost: 'smtp.mail.yahoo.com',
    smtpPort: 465,
    smtpSecure: true,
    domains: ['yahoo.com', 'ymail.com'],
  ),
  ProviderPreset(
    id: 'fastmail',
    label: 'Fastmail',
    hint: 'Requires an app password',
    imapHost: 'imap.fastmail.com',
    imapPort: 993,
    imapSecure: true,
    smtpHost: 'smtp.fastmail.com',
    smtpPort: 465,
    smtpSecure: true,
    domains: ['fastmail.com', 'fastmail.fm'],
  ),
];

ProviderPreset? presetForEmail(String email) {
  final at = email.indexOf('@');
  if (at < 0) return null;
  final domain = email.substring(at + 1).toLowerCase();
  for (final p in providers) {
    if (p.domains.contains(domain)) return p;
  }
  return null;
}
