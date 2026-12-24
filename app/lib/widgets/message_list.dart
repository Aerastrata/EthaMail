import 'package:flutter/material.dart';

import '../format.dart';
import '../mail_controller.dart';
import '../models.dart';
import '../theme.dart';
import 'avatar.dart';
import 'window_bar.dart';

/// The open folder's messages: search, pull to refresh, swipe to archive or
/// delete, and older mail loaded as you scroll.
class MessageList extends StatefulWidget {
  const MessageList({
    super.key,
    required this.mail,
    required this.onOpen,
    this.onMenu,
    required this.onSettings,
    required this.accountButton,
    this.showWindowButtons = false,
    this.inlineSearch = false,
    this.compact = false,
  });
  final MailController mail;
  final void Function(MessageSummary) onOpen;
  final VoidCallback? onMenu;
  final VoidCallback onSettings;

  /// Your profile picture; opens the account card.
  final Widget accountButton;

  /// Tighter rows (Settings → Density).
  final bool compact;
  final bool showWindowButtons;

  /// Wide screens: a search bar always shown under the title, as in the
  /// original layout. Phones: a search button that turns the title into one.
  final bool inlineSearch;

  @override
  State<MessageList> createState() => _MessageListState();
}

class _MessageListState extends State<MessageList> {
  final _search = TextEditingController();
  bool _searching = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _closeSearch() {
    setState(() => _searching = false);
    _search.clear();
    if (widget.mail.searchQuery != null) widget.mail.search('');
  }

  @override
  Widget build(BuildContext context) {
    final mail = widget.mail;
    final e = Eth.of(context);
    final title = mail.activeFolder?.title ?? 'Inbox';

    return Column(
      children: [
        SafeArea(
          bottom: false,
          child: WindowDragArea(
            child: SizedBox(
              height: 60,
              child: Row(
                children: [
                  const SizedBox(width: 6),
                  if (widget.onMenu != null)
                    IconButton(
                      onPressed: widget.onMenu,
                      icon: const Icon(Icons.menu),
                      tooltip: 'Folders',
                    ),
                  if (!_searching) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: e.ink,
                        ),
                      ),
                    ),
                    if (!widget.inlineSearch)
                      IconButton(
                        tooltip: 'Search',
                        icon: const Icon(Icons.search),
                        onPressed: () => setState(() => _searching = true),
                      ),
                    // Phones keep the bar clean like Proton's: refresh is
                    // pull-down, settings and accounts live in the drawer.
                    if (widget.inlineSearch) ...[
                      IconButton(
                        tooltip: 'Refresh',
                        icon: const Icon(Icons.refresh),
                        onPressed: mail.loading ? null : mail.refresh,
                      ),
                      IconButton(
                        tooltip: 'Settings',
                        icon: const Icon(Icons.settings_outlined),
                        onPressed: widget.onSettings,
                      ),
                      Padding(
                        padding: const EdgeInsets.only(right: 10, left: 2),
                        child: widget.accountButton,
                      ),
                    ] else
                      const SizedBox(width: 6),
                  ] else if (!widget.inlineSearch)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 0, 6, 0),
                        child: TextField(
                          controller: _search,
                          autofocus: true,
                          textInputAction: TextInputAction.search,
                          onSubmitted: mail.search,
                          decoration: InputDecoration(
                            hintText: 'Search $title',
                            prefixIcon: const Icon(Icons.search, size: 20),
                            suffixIcon: IconButton(
                              icon: const Icon(Icons.close, size: 20),
                              tooltip: 'Close search',
                              onPressed: _closeSearch,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (widget.showWindowButtons) const WindowButtons(),
                ],
              ),
            ),
          ),
        ),
        if (widget.inlineSearch)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: SizedBox(
              height: 40,
              child: ListenableBuilder(
                listenable: _search,
                builder: (context, _) => TextField(
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  onSubmitted: mail.search,
                  style: const TextStyle(fontSize: 13.5),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    hintText: 'Search mail',
                    prefixIcon: const Icon(Icons.search, size: 19),
                    suffixIcon: _search.text.isEmpty && mail.searchQuery == null
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close, size: 18),
                            tooltip: 'Clear search',
                            onPressed: _closeSearch,
                          ),
                  ),
                ),
              ),
            ),
          ),
        if (mail.loading)
          const LinearProgressIndicator(minHeight: 2)
        else
          const SizedBox(height: 2),
        // The header above already makes room for the phone's status bar;
        // without this the list would add that space again as a gap.
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: _body(context),
          ),
        ),
      ],
    );
  }

  Widget _body(BuildContext context) {
    final mail = widget.mail;
    final e = Eth.of(context);
    if (!mail.loading && mail.messages.isEmpty) {
      return RefreshIndicator(
        onRefresh: mail.refresh,
        child: ListView(
          children: [
            const SizedBox(height: 120),
            Icon(
              mail.searchQuery != null
                  ? Icons.search_off
                  : Icons.mark_email_read_outlined,
              size: 48,
              color: e.inkMute,
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                mail.searchQuery != null
                    ? 'No messages match "${mail.searchQuery}".'
                    : 'Nothing here.',
                style: TextStyle(color: e.inkSoft),
              ),
            ),
          ],
        ),
      );
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.pixels > n.metrics.maxScrollExtent - 400) mail.loadMore();
        return false;
      },
      child: RefreshIndicator(
        onRefresh: mail.refresh,
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: mail.messages.length + (mail.hasMore ? 1 : 0),
          itemBuilder: (context, i) {
            if (i >= mail.messages.length) {
              return const Padding(
                padding: EdgeInsets.all(20),
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              );
            }
            final m = mail.messages[i];
            return _SwipeRow(
              key: ValueKey(m.key),
              mail: mail,
              message: m,
              child: _MessageRow(
                message: m,
                selected: m.key == mail.selectedKey,
                compact: widget.compact,
                account: mail.combined ? mail.sourceOf(m.acct)?.email : null,
                showRecipient: mail.isSentView,
                onTap: () => widget.onOpen(m),
                onStar: () => mail.toggleStar(m),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SwipeRow extends StatelessWidget {
  const _SwipeRow({
    super.key,
    required this.mail,
    required this.message,
    required this.child,
  });
  final MailController mail;
  final MessageSummary message;
  final Widget child;

  Widget _bg(Color c, IconData icon, String label, Alignment align) =>
      Container(
        color: c,
        alignment: align,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final canArchive = mail.canMove(message, 'archive');
    final canTrash = mail.canMove(message, 'trash');
    return Dismissible(
      key: ValueKey('swipe-${message.key}'),
      direction: canArchive && canTrash
          ? DismissDirection.horizontal
          : canArchive
          ? DismissDirection.startToEnd
          : canTrash
          ? DismissDirection.endToStart
          : DismissDirection.none,
      background: _bg(
        Eth.aurora600,
        Icons.archive_outlined,
        'Archive',
        Alignment.centerLeft,
      ),
      secondaryBackground: _bg(
        const Color(0xFFC0392B),
        Icons.delete_outline,
        'Delete',
        Alignment.centerRight,
      ),
      confirmDismiss: (dir) => dir == DismissDirection.startToEnd
          ? mail.moveTo(message, 'archive', 'archived')
          : mail.moveTo(message, 'trash', 'moved to Trash'),
      child: child,
    );
  }
}

class _MessageRow extends StatelessWidget {
  const _MessageRow({
    required this.message,
    required this.selected,
    required this.showRecipient,
    required this.onTap,
    required this.onStar,
    this.compact = false,
    this.account,
  });
  final MessageSummary message;
  final bool compact;

  /// Which account it arrived in (combined inbox only).
  final String? account;
  final bool selected;
  final bool showRecipient;
  final VoidCallback onTap;
  final VoidCallback onStar;

  @override
  Widget build(BuildContext context) {
    final e = Eth.of(context);
    final accent = Theme.of(context).colorScheme.primary;
    final m = message;
    final unread = !m.seen;
    final who = showRecipient
        ? 'To: ${m.to.isEmpty ? '(no recipient)' : m.to.map(displayNameOf).join(', ')}'
        : displayNameOf(m.from.isEmpty ? null : m.from.first);
    final weight = unread ? FontWeight.w700 : FontWeight.w500;

    return Material(
      color: selected ? accent.withValues(alpha: 0.10) : e.canvas,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: compact
              ? const EdgeInsets.fromLTRB(14, 6, 6, 6)
              : const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Avatar(
                showRecipient
                    ? (m.to.isEmpty ? null : m.to.first)
                    : (m.from.isEmpty ? null : m.from.first),
                size: compact ? 30 : 38,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (unread)
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(right: 6),
                            decoration: const BoxDecoration(
                              color: Eth.ember,
                              shape: BoxShape.circle,
                            ),
                          ),
                        Expanded(
                          child: Text(
                            who,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: weight,
                              color: e.ink,
                            ),
                          ),
                        ),
                        if (m.hasAttachments)
                          Padding(
                            padding: const EdgeInsets.only(left: 4),
                            child: Icon(
                              Icons.attach_file,
                              size: 15,
                              color: e.inkMute,
                            ),
                          ),
                        const SizedBox(width: 6),
                        Text(
                          formatDate(m.date),
                          style: TextStyle(
                            fontSize: 12,
                            color: unread ? accent : e.inkMute,
                            fontWeight: unread
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: compact ? 1 : 3),
                    Text(
                      m.subject,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: weight,
                        color: unread ? e.ink : e.inkSoft,
                      ),
                    ),
                    if (account != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          account!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: e.inkMute),
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: m.flagged ? 'Unstar' : 'Star',
                onPressed: onStar,
                icon: Icon(
                  m.flagged ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: m.flagged ? Eth.ember : e.inkMute,
                  size: 21,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
