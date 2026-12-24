/// Data shapes mirroring the server's JSON (server/src/types.ts).
class Address {
  final String? name;
  final String? address;
  const Address({this.name, this.address});

  factory Address.fromJson(Map<String, dynamic> j) =>
      Address(name: j['name'] as String?, address: j['address'] as String?);
}

List<Address> _addresses(dynamic v) => v is List
    ? v.map((e) => Address.fromJson(e as Map<String, dynamic>)).toList()
    : const [];

class Mailbox {
  final String path;
  final String name;
  final String? role;
  const Mailbox({required this.path, required this.name, this.role});

  factory Mailbox.fromJson(Map<String, dynamic> j) => Mailbox(
    path: j['path'] as String,
    name: j['name'] as String,
    role: j['role'] as String?,
  );

  String get title =>
      role == null ? name : role![0].toUpperCase() + role!.substring(1);
}

class MessageSummary {
  final int uid;
  final String subject;
  final List<Address> from;
  final List<Address> to;
  final DateTime? date;
  final bool seen;
  final bool flagged;
  final bool answered;
  final bool hasAttachments;
  final int size;

  /// Which signed-in account and folder this came from (set by the app, not
  /// the server), so a combined inbox knows where to send actions.
  final String acct;
  final String mailbox;

  /// Unique across accounts and folders.
  String get key => '$acct|$mailbox|$uid';

  const MessageSummary({
    this.acct = '',
    this.mailbox = '',
    required this.uid,
    required this.subject,
    required this.from,
    required this.to,
    required this.date,
    required this.seen,
    required this.flagged,
    required this.answered,
    required this.hasAttachments,
    required this.size,
  });

  factory MessageSummary.fromJson(Map<String, dynamic> j) => MessageSummary(
    uid: j['uid'] as int,
    subject: (j['subject'] as String?) ?? '(no subject)',
    from: _addresses(j['from']),
    to: _addresses(j['to']),
    date: j['date'] == null
        ? null
        : DateTime.tryParse(j['date'] as String)?.toLocal(),
    seen: j['seen'] == true,
    flagged: j['flagged'] == true,
    answered: j['answered'] == true,
    hasAttachments: j['hasAttachments'] == true,
    size: (j['size'] as num?)?.toInt() ?? 0,
  );

  MessageSummary tagged(String acct, String mailbox) => MessageSummary(
    acct: acct,
    mailbox: mailbox,
    uid: uid,
    subject: subject,
    from: from,
    to: to,
    date: date,
    seen: seen,
    flagged: flagged,
    answered: answered,
    hasAttachments: hasAttachments,
    size: size,
  );

  MessageSummary copyWith({bool? seen, bool? flagged}) => MessageSummary(
    acct: acct,
    mailbox: mailbox,
    uid: uid,
    subject: subject,
    from: from,
    to: to,
    date: date,
    seen: seen ?? this.seen,
    flagged: flagged ?? this.flagged,
    answered: answered,
    hasAttachments: hasAttachments,
    size: size,
  );
}

class AttachmentMeta {
  final String filename;
  final String contentType;
  final int size;
  const AttachmentMeta({
    required this.filename,
    required this.contentType,
    required this.size,
  });

  factory AttachmentMeta.fromJson(Map<String, dynamic> j) => AttachmentMeta(
    filename: (j['filename'] as String?) ?? 'attachment',
    contentType: (j['contentType'] as String?) ?? 'application/octet-stream',
    size: (j['size'] as num?)?.toInt() ?? 0,
  );
}

class MessageDetail {
  final MessageSummary summary;
  final List<Address> cc;
  final List<Address> replyTo;
  final String? messageId;
  final String? html;
  final String? text;
  final List<AttachmentMeta> attachments;

  const MessageDetail({
    required this.summary,
    required this.cc,
    required this.replyTo,
    required this.messageId,
    required this.html,
    required this.text,
    required this.attachments,
  });

  int get uid => summary.uid;
  String get subject => summary.subject;
  List<Address> get from => summary.from;
  List<Address> get to => summary.to;
  DateTime? get date => summary.date;

  factory MessageDetail.fromJson(Map<String, dynamic> j) => MessageDetail(
    summary: MessageSummary.fromJson(j),
    cc: _addresses(j['cc']),
    replyTo: _addresses(j['replyTo']),
    messageId: j['messageId'] as String?,
    html: j['html'] as String?,
    text: j['text'] as String?,
    attachments: (j['attachments'] as List? ?? const [])
        .map((e) => AttachmentMeta.fromJson(e as Map<String, dynamic>))
        .toList(),
  );

  MessageDetail withSummary(MessageSummary s) => MessageDetail(
    summary: s,
    cc: cc,
    replyTo: replyTo,
    messageId: messageId,
    html: html,
    text: text,
    attachments: attachments,
  );
}

/// Everything POST /api/connect needs. Kept on the device (secure storage on
/// mobile, localStorage on web) to sign back in silently after restarts.
class ConnectPayload {
  final String email;
  final String? displayName;
  final String imapHost;
  final int imapPort;
  final bool imapSecure;
  final String smtpHost;
  final int smtpPort;
  final bool smtpSecure;
  final String? user;
  final String password;
  final bool verifySmtp;

  const ConnectPayload({
    required this.email,
    this.displayName,
    required this.imapHost,
    required this.imapPort,
    required this.imapSecure,
    required this.smtpHost,
    required this.smtpPort,
    required this.smtpSecure,
    this.user,
    required this.password,
    this.verifySmtp = false,
  });

  Map<String, dynamic> toJson() => {
    'email': email,
    if (displayName != null && displayName!.isNotEmpty)
      'displayName': displayName,
    'imapHost': imapHost,
    'imapPort': imapPort,
    'imapSecure': imapSecure,
    'smtpHost': smtpHost,
    'smtpPort': smtpPort,
    'smtpSecure': smtpSecure,
    if (user != null && user!.isNotEmpty) 'user': user,
    'password': password,
    'verifySmtp': verifySmtp,
  };

  factory ConnectPayload.fromJson(Map<String, dynamic> j) => ConnectPayload(
    email: j['email'] as String,
    displayName: j['displayName'] as String?,
    imapHost: j['imapHost'] as String,
    imapPort: (j['imapPort'] as num).toInt(),
    imapSecure: j['imapSecure'] == true,
    smtpHost: j['smtpHost'] as String,
    smtpPort: (j['smtpPort'] as num).toInt(),
    smtpSecure: j['smtpSecure'] == true,
    user: j['user'] as String?,
    password: (j['password'] as String?) ?? '',
    verifySmtp: j['verifySmtp'] == true,
  );
}

class Account {
  final String email;
  final String? displayName;
  const Account(this.email, [this.displayName]);
}
