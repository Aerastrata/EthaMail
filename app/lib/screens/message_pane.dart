import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../format.dart';
import '../mail_controller.dart';
import '../models.dart';
import '../platform/save_file.dart';
import '../theme.dart';
import '../widgets/avatar.dart';
import '../widgets/email_html.dart';
import '../widgets/html_view.dart';
import '../widgets/window_bar.dart';

enum ComposeKind { reply, replyAll, forward }

/// One opened message: actions, headers, attachments and body. Used as the
/// right-hand pane on wide screens and as its own page on phones.
class MessagePane extends StatefulWidget {
  const MessagePane({
    super.key,
    required this.mail,
    required this.summary,
    required this.onClose,
    required this.onCompose,
    this.asPage = false,
    this.showWindowButtons = false,
    this.blendEmails = true,
  });
  final MailController mail;
  final MessageSummary summary;
  final VoidCallback onClose;
  final void Function(MessageDetail, ComposeKind) onCompose;
  final bool asPage;
  final bool showWindowButtons;
  final bool blendEmails;

  @override
  State<MessagePane> createState() => _MessagePaneState();
}

class _MessagePaneState extends State<MessagePane> {
  MessageDetail? _detail;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(MessagePane old) {
    super.didUpdateWidget(old);
    if (old.summary.uid != widget.summary.uid) _load();
  }

  Future<void> _load() async {
    final uid = widget.summary.uid;
    setState(() {
      _detail = widget.mail.cached(widget.summary);
      _error = null;
    });
    try {
      final d = await widget.mail.load(widget.summary);
      if (mounted && uid == widget.summary.uid) setState(() => _detail = d);
    } catch (e) {
      if (mounted && uid == widget.summary.uid) setState(() => _error = e);
    }
  }

  MessageSummary get _current =>
      widget.mail.byKey(widget.summary.key) ?? widget.summary;

  Future<void> _move(String role, String verb) async {
    final ok = await widget.mail.moveTo(_current, role, verb);
    if (ok) widget.onClose();
  }

  Future<void> _download(int index, AttachmentMeta a) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await widget.mail
          .apiFor(widget.summary)
          .attachment(widget.summary.uid, widget.summary.mailbox, index);
      await saveFile(a.filename, a.contentType, bytes);
    } on ApiError catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text("Couldn't open ${a.filename}.")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = Eth.of(context);
    final mail = widget.mail;
    final current = _current;
    final archiveOk = mail.canMove(current, 'archive');
    final trashOk = mail.canMove(current, 'trash');
    final d = _detail;

    final toolbar = SafeArea(
      bottom: false,
      left: false,
      child: WindowDragArea(
        child: SizedBox(
          height: 60,
          child: Row(
            children: [
              const SizedBox(width: 6),
              // Phones keep the usual back arrow on the left; the side pane on
              // wide screens has no close button (Esc closes it).
              if (widget.asPage)
                IconButton(
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: widget.onClose,
                ),
              const Spacer(),
              if (archiveOk)
                IconButton(
                  tooltip: 'Archive',
                  icon: const Icon(Icons.archive_outlined),
                  onPressed: () => _move('archive', 'archived'),
                ),
              if (trashOk)
                IconButton(
                  tooltip: 'Delete',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _move('trash', 'moved to Trash'),
                ),
              IconButton(
                tooltip: 'Mark unread',
                icon: const Icon(Icons.mark_email_unread_outlined),
                onPressed: () {
                  mail.markUnread(current);
                  widget.onClose();
                },
              ),
              IconButton(
                tooltip: current.flagged ? 'Unstar' : 'Star',
                icon: Icon(
                  current.flagged
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  color: current.flagged ? Eth.ember : null,
                ),
                onPressed: () => setState(() => mail.toggleStar(current)),
              ),
              if (widget.showWindowButtons)
                const WindowButtons()
              else
                const SizedBox(width: 6),
            ],
          ),
        ),
      ),
    );

    Widget body;
    if (_error != null) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error.toString(), style: TextStyle(color: e.inkSoft)),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _load, child: const Text('Try again')),
          ],
        ),
      );
    } else if (d == null) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(detail: d, current: current),
          if (d.attachments.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < d.attachments.length; i++)
                    ActionChip(
                      avatar: const Icon(Icons.attach_file, size: 16),
                      label: Text(
                        '${d.attachments[i].filename}  ${formatSize(d.attachments[i].size)}',
                        overflow: TextOverflow.ellipsis,
                      ),
                      onPressed: () => _download(i, d.attachments[i]),
                    ),
                ],
              ),
            ),
          Divider(color: e.border),
          Expanded(
            child: d.html != null && d.html!.trim().isNotEmpty
                ? HtmlView(
                    key: ValueKey(d.uid),
                    html: d.html!,
                    style: EmailStyle(
                      blend: widget.blendEmails,
                      dark: Theme.of(context).brightness == Brightness.dark,
                      background: e.surface,
                      ink: e.ink,
                      link: Theme.of(context).colorScheme.primary,
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
                    child: SelectableText(
                      d.text ?? '',
                      style: TextStyle(fontSize: 15, height: 1.5, color: e.ink),
                    ),
                  ),
          ),
          Divider(color: e.border),
          SafeArea(
            top: false,
            left: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: LayoutBuilder(
                builder: (context, box) {
                  void reply() => widget.onCompose(d, ComposeKind.reply);
                  void all() => widget.onCompose(d, ComposeKind.replyAll);
                  void fwd() => widget.onCompose(d, ComposeKind.forward);
                  if (box.maxWidth < 440) {
                    // Phones: one even row, like Proton's.
                    Widget b(IconData i, String t, VoidCallback f) => Expanded(
                      child: TextButton(
                        onPressed: f,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(i, size: 22),
                            const SizedBox(height: 3),
                            Text(t, style: const TextStyle(fontSize: 12.5)),
                          ],
                        ),
                      ),
                    );
                    return Row(
                      children: [
                        b(Icons.reply, 'Reply', reply),
                        b(Icons.reply_all, 'Reply all', all),
                        b(Icons.forward, 'Forward', fwd),
                      ],
                    );
                  }
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: reply,
                        icon: const Icon(Icons.reply, size: 18),
                        label: const Text('Reply'),
                      ),
                      OutlinedButton.icon(
                        onPressed: all,
                        icon: const Icon(Icons.reply_all, size: 18),
                        label: const Text('Reply all'),
                      ),
                      OutlinedButton.icon(
                        onPressed: fwd,
                        icon: const Icon(Icons.forward, size: 18),
                        label: const Text('Forward'),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      );
    }

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
      },
      child: Focus(
        autofocus: true,
        child: Material(
          color: e.surface,
          child: Column(
            children: [
              toolbar,
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.detail, required this.current});
  final MessageDetail detail;
  final MessageSummary current;

  @override
  Widget build(BuildContext context) {
    final e = Eth.of(context);
    final from = detail.from.isEmpty ? null : detail.from.first;
    // Phones: the date goes under the sender instead of squeezing it.
    final narrow = MediaQuery.sizeOf(context).width < 520;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(
            detail.subject,
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w700,
              color: e.ink,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Avatar(from, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayNameOf(from),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14.5,
                        color: e.ink,
                      ),
                    ),
                    if (from?.address != null)
                      Text(
                        from!.address!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: e.inkSoft),
                      ),
                    if (narrow) ...[
                      const SizedBox(height: 2),
                      Text(
                        formatFullDate(detail.date),
                        style: TextStyle(fontSize: 12, color: e.inkMute),
                      ),
                    ],
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (detail.to.isNotEmpty)
                          'To: ${addressLine(detail.to)}',
                        if (detail.cc.isNotEmpty)
                          'Cc: ${addressLine(detail.cc)}',
                      ].join('   '),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: e.inkMute),
                    ),
                  ],
                ),
              ),
              if (!narrow)
                Text(
                  formatFullDate(detail.date),
                  style: TextStyle(fontSize: 12, color: e.inkMute),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
