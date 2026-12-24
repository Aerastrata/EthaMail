import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../widgets/click_shield.dart';

import '../accounts.dart';
import '../api.dart';
import '../format.dart';
import '../models.dart';
import '../theme.dart';
import 'message_pane.dart';

const _maxAttachBytes = 20 * 1024 * 1024;

class Draft {
  final String to, cc, bcc, subject, body;
  final String? inReplyTo, references;
  const Draft({
    this.to = '',
    this.cc = '',
    this.bcc = '',
    this.subject = '',
    this.body = '',
    this.inReplyTo,
    this.references,
  });

  factory Draft.from(MessageDetail m, ComposeKind kind, String myEmail) {
    if (kind == ComposeKind.forward) {
      return Draft(
        subject: RegExp(r'^fwd?:', caseSensitive: false).hasMatch(m.subject)
            ? m.subject
            : 'Fwd: ${m.subject}',
        body: [
          '\n\n---------- Forwarded message ----------',
          'From: ${addressLine(m.from)}',
          'Date: ${formatFullDate(m.date)}',
          'Subject: ${m.subject}',
          'To: ${addressLine(m.to)}',
          '',
          m.text ?? '',
        ].join('\n'),
      );
    }
    final replyTo = m.replyTo.isNotEmpty
        ? m.replyTo.first
        : (m.from.isEmpty ? null : m.from.first);
    final mine = myEmail.toLowerCase();
    final others = kind == ComposeKind.replyAll
        ? [...m.to, ...m.cc]
              .map((a) => a.address)
              .whereType<String>()
              .where((a) => a.toLowerCase() != mine && a != replyTo?.address)
              .toSet()
              .join(', ')
        : '';
    final quoted = (m.text ?? '').split('\n').map((l) => '> $l').join('\n');
    return Draft(
      to: fullAddress(replyTo),
      cc: others,
      subject: RegExp(r'^re:', caseSensitive: false).hasMatch(m.subject)
          ? m.subject
          : 'Re: ${m.subject}',
      body:
          '\n\nOn ${formatFullDate(m.date)}, ${addressLine(m.from)} wrote:\n$quoted\n',
      inReplyTo: m.messageId,
      references: m.messageId,
    );
  }
}

String _escape(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

String bodyToHtml(String body) =>
    '<div style="font-family:sans-serif;font-size:14px;line-height:1.5">'
    '${_escape(body).replaceAll('\n', '<br>')}</div>';

class ComposeScreen extends StatefulWidget {
  const ComposeScreen({
    super.key,
    required this.senders,
    required this.sender,
    this.draft = const Draft(),
    this.onDone,
    this.onMinimize,
  });

  /// Accounts you can send from, and the one picked to start with.
  final List<Source> senders;
  final Source sender;
  final Draft draft;

  /// When shown as a floating window instead of a route: called with true
  /// once sent, or false when discarded.
  final ValueChanged<bool>? onDone;
  final VoidCallback? onMinimize;

  @override
  State<ComposeScreen> createState() => _ComposeScreenState();
}

class _ComposeScreenState extends State<ComposeScreen> {
  late final _to = TextEditingController(text: widget.draft.to);
  late final _cc = TextEditingController(text: widget.draft.cc);
  late final _bcc = TextEditingController(text: widget.draft.bcc);
  late final _subject = TextEditingController(text: widget.draft.subject);
  late final _body = TextEditingController(text: widget.draft.body);
  late bool _showCc = widget.draft.cc.isNotEmpty || widget.draft.bcc.isNotEmpty;
  final _attachments = <OutgoingAttachment>[];
  late Source _sender = widget.sender;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Replies and forwards: start typing above the quoted text.
    _body.selection = const TextSelection.collapsed(offset: 0);
  }

  @override
  void dispose() {
    for (final c in [_to, _cc, _bcc, _subject, _body]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _dirty =>
      _to.text != widget.draft.to ||
      _subject.text != widget.draft.subject ||
      _body.text != widget.draft.body ||
      _attachments.isNotEmpty;

  Future<void> _pick() async {
    final files = await FilePicker.pickFiles();
    final added = <OutgoingAttachment>[];
    String? error;
    for (final f in files) {
      if ((await f.length() ?? 0) > _maxAttachBytes) {
        error = '"${f.name}" is larger than 20 MB.';
        continue;
      }
      added.add(
        OutgoingAttachment(f.name, _mimeFor(f.name), await f.readAsBytes()),
      );
    }
    if (!mounted) return;
    setState(() {
      _attachments.addAll(added);
      if (error != null) _error = error;
    });
  }

  Future<void> _send() async {
    if (_to.text.trim().isEmpty) {
      setState(() => _error = 'Add at least one recipient.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await _sender.api.send(
        to: _to.text.trim(),
        cc: _cc.text.trim(),
        bcc: _bcc.text.trim(),
        subject: _subject.text.trim().isEmpty
            ? '(no subject)'
            : _subject.text.trim(),
        text: _body.text,
        html: bodyToHtml(_body.text),
        inReplyTo: widget.draft.inReplyTo,
        references: widget.draft.references,
        attachments: _attachments,
      );
      if (!mounted) return;
      if (widget.onDone != null) {
        widget.onDone!(true);
      } else {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = e.toString();
        });
      }
    }
  }

  Future<bool> _confirmDiscard() async {
    if (!_dirty) return true;
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => ClickShield(
        child: AlertDialog(
          title: const Text('Discard this message?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Keep editing'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Discard'),
            ),
          ],
        ),
      ),
    );
    return r == true;
  }

  Widget _field(
    String label,
    TextEditingController c, {
    Widget? trailing,
    TextInputType? type,
    bool autofocus = false,
  }) => Row(
    children: [
      SizedBox(
        width: 64,
        child: Text(
          label,
          style: TextStyle(color: Eth.of(context).inkMute, fontSize: 14),
        ),
      ),
      Expanded(
        child: TextField(
          controller: c,
          autofocus: autofocus,
          keyboardType: type,
          decoration: const InputDecoration(
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
          ),
        ),
      ),
      ?trailing,
    ],
  );

  Future<void> _discard() async {
    if (widget.onDone == null) {
      Navigator.maybePop(context);
    } else if (await _confirmDiscard()) {
      widget.onDone!(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = Eth.of(context);
    final scaffold = _scaffold(e);
    if (widget.onDone != null) return scaffold;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard() && context.mounted) {
          Navigator.of(context).pop(false);
        }
      },
      child: scaffold,
    );
  }

  Widget _scaffold(Eth e) {
    return Scaffold(
      backgroundColor: e.surface,
      appBar: AppBar(
        backgroundColor: e.surface,
        title: const Text('New message'),
        automaticallyImplyLeading: false,
        leading: widget.onDone != null
            ? null
            : IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'Discard',
                onPressed: _discard,
              ),
        titleSpacing: widget.onDone != null ? 20 : null,
        actions: [
          if (widget.onMinimize != null)
            IconButton(
              tooltip: 'Minimise',
              icon: const Icon(Icons.minimize),
              onPressed: widget.onMinimize,
            ),
          if (widget.onDone != null)
            IconButton(
              tooltip: 'Discard',
              icon: const Icon(Icons.delete_outline),
              onPressed: _sending ? null : _discard,
            ),
          IconButton(
            tooltip: 'Attach files',
            icon: const Icon(Icons.attach_file),
            onPressed: _sending ? null : _pick,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FilledButton.icon(
              onPressed: _sending ? null : _send,
              icon: _sending
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send, size: 18),
              label: const Text('Send'),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: widget.senders.length < 2
                  ? Text(
                      'From  ${_sender.email}',
                      style: TextStyle(color: e.inkMute, fontSize: 13),
                    )
                  : Row(
                      children: [
                        Text(
                          'From  ',
                          style: TextStyle(color: e.inkMute, fontSize: 13),
                        ),
                        DropdownButton<Source>(
                          value: _sender,
                          isDense: true,
                          underline: const SizedBox(),
                          style: TextStyle(color: e.ink, fontSize: 13),
                          items: [
                            for (final s in widget.senders)
                              DropdownMenuItem(
                                value: s,
                                child: Text(
                                  s.profile.name == null
                                      ? s.email
                                      : '${s.profile.name} <${s.email}>',
                                ),
                              ),
                          ],
                          onChanged: _sending
                              ? null
                              : (s) => setState(() => _sender = s ?? _sender),
                        ),
                      ],
                    ),
            ),
            Divider(color: e.border),
            _field(
              'To',
              _to,
              type: TextInputType.emailAddress,
              autofocus: widget.draft.to.isEmpty,
              trailing: _showCc
                  ? null
                  : TextButton(
                      onPressed: () => setState(() => _showCc = true),
                      child: const Text('Cc/Bcc'),
                    ),
            ),
            Divider(color: e.border),
            if (_showCc) ...[
              _field('Cc', _cc, type: TextInputType.emailAddress),
              Divider(color: e.border),
              _field('Bcc', _bcc, type: TextInputType.emailAddress),
              Divider(color: e.border),
            ],
            _field('Subject', _subject),
            Divider(color: e.border),
            if (_attachments.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final a in _attachments)
                      InputChip(
                        avatar: const Icon(Icons.attach_file, size: 16),
                        label: Text(
                          '${a.filename}  ${formatSize(a.bytes.length)}',
                        ),
                        onDeleted: () => setState(() => _attachments.remove(a)),
                      ),
                  ],
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  _error!,
                  style: const TextStyle(color: Color(0xFFE5534B)),
                ),
              ),
            TextField(
              controller: _body,
              autofocus: widget.draft.to.isNotEmpty,
              maxLines: null,
              minLines: 14,
              keyboardType: TextInputType.multiline,
              style: TextStyle(fontSize: 15, height: 1.5, color: e.ink),
              decoration: const InputDecoration(
                hintText: 'Write your message',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _mimeFor(String name) {
  final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
  return const {
        'pdf': 'application/pdf',
        'png': 'image/png',
        'jpg': 'image/jpeg',
        'jpeg': 'image/jpeg',
        'gif': 'image/gif',
        'webp': 'image/webp',
        'heic': 'image/heic',
        'txt': 'text/plain',
        'csv': 'text/csv',
        'html': 'text/html',
        'zip': 'application/zip',
        'doc': 'application/msword',
        'docx':
            'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'xls': 'application/vnd.ms-excel',
        'xlsx':
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        'ppt': 'application/vnd.ms-powerpoint',
        'pptx':
            'application/vnd.openxmlformats-officedocument.presentationml.presentation',
        'mp3': 'audio/mpeg',
        'mp4': 'video/mp4',
      }[ext] ??
      'application/octet-stream';
}
