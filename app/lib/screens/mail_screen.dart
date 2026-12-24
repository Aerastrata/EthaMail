import 'package:flutter/material.dart';

import '../accounts.dart';
import '../mail_controller.dart';
import '../models.dart';
import '../settings.dart';
import '../theme.dart';
import '../widgets/avatar.dart';
import '../widgets/click_shield.dart';
import '../widgets/folder_list.dart';
import '../widgets/message_list.dart';
import '../widgets/window_bar.dart';
import 'account_card.dart';
import 'compose_screen.dart';
import 'message_pane.dart';
import 'settings_sheet.dart';

/// The signed-in app. Phones: folder drawer + list, messages open as pages.
/// Wider: folders pinned (or an icon rail when collapsed), and the message
/// opens beside or below the list, or full window (Settings → Reading pane).
class MailScreen extends StatefulWidget {
  const MailScreen({
    super.key,
    required this.mail,
    required this.accounts,
    required this.settings,
  });
  final MailController mail;
  final Accounts accounts;
  final AppSettings settings;

  @override
  State<MailScreen> createState() => _MailScreenState();
}

class _MailScreenState extends State<MailScreen> {
  final _scaffold = GlobalKey<ScaffoldState>();
  bool _foldersCollapsed = false;

  /// The compose window on wide screens.
  Draft? _draft;
  Source? _draftSender;
  int _draftGen = 0;
  bool _draftMinimized = false;
  MailController get mail => widget.mail;
  Accounts get accounts => widget.accounts;
  AppSettings get settings => widget.settings;

  @override
  void initState() {
    super.initState();
    mail.addListener(_showNotice);
    mail.init();
  }

  @override
  void dispose() {
    mail.removeListener(_showNotice);
    super.dispose();
  }

  void _showNotice() {
    final n = mail.takeNotice();
    if (n != null && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(n)));
    }
  }

  List<Source> get _senders => accounts.sources.where((s) => s.online).toList();

  Future<void> _compose([Draft draft = const Draft(), Source? from]) async {
    final sender = from ?? accounts.primary;
    if (sender == null) return;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    if (wide) {
      setState(() {
        _draft = draft;
        _draftSender = sender;
        _draftGen++;
        _draftMinimized = false;
      });
      return;
    }
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) =>
            ComposeScreen(senders: _senders, sender: sender, draft: draft),
      ),
    );
    if (sent == true) _sent();
  }

  void _sent() {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Message sent.')));
      if (mail.isSentView) mail.refresh();
    }
  }

  void _composeFrom(MessageDetail d, ComposeKind kind) {
    final from = mail.sourceOf(d.summary.acct) ?? accounts.primary;
    _compose(Draft.from(d, kind, from?.email ?? ''), from);
  }

  void _settings() => showSettingsSheet(context, settings: settings);

  Widget _accountButton() {
    final current = accounts.byId(accounts.current);
    return Tooltip(
      message: accounts.combined
          ? 'All inboxes'
          : '${current?.profile.label}\n${current?.email}',
      child: Builder(
        builder: (context) => InkWell(
          customBorder: const CircleBorder(),
          onTap: () {
            final box = context.findRenderObject() as RenderBox?;
            showAccountCard(
              context,
              accounts: accounts,
              mail: mail,
              anchor: box == null
                  ? null
                  : box.localToGlobal(Offset.zero) & box.size,
            );
          },
          child: accounts.combined
              ? AllAccountsAvatar([for (final s in accounts.sources) s.profile])
              : ProfileAvatar(current?.profile),
        ),
      ),
    );
  }

  /// Top of the phone drawer, like Proton's: who's signed in; tap to switch
  /// accounts, add one or sign out.
  Widget _drawerAccount(Eth e) {
    final current = accounts.byId(accounts.current);
    final combined = accounts.combined;
    return SafeArea(
      bottom: false,
      child: InkWell(
        onTap: () {
          _scaffold.currentState?.closeDrawer();
          showAccountCard(context, accounts: accounts, mail: mail);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 12, 16),
          child: Row(
            children: [
              combined
                  ? AllAccountsAvatar([
                      for (final s in accounts.sources) s.profile,
                    ], size: 44)
                  : ProfileAvatar(current?.profile, size: 44),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      combined ? 'All inboxes' : current?.profile.label ?? '',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: e.ink,
                      ),
                    ),
                    Text(
                      combined
                          ? '${accounts.sources.length} accounts'
                          : current?.email ?? '',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: e.inkSoft),
                    ),
                  ],
                ),
              ),
              Icon(Icons.unfold_more, color: e.inkMute),
            ],
          ),
        ),
      ),
    );
  }

  void _open(MessageSummary m, bool inline) {
    mail.select(m.key);
    if (inline) return;
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (c) => ListenableBuilder(
              listenable: mail,
              builder: (c, _) => Scaffold(
                body: MessagePane(
                  mail: mail,
                  summary: m,
                  asPage: true,
                  showWindowButtons: true,
                  blendEmails: settings.blendEmails,
                  onClose: () => Navigator.of(c).maybePop(),
                  onCompose: _composeFrom,
                ),
              ),
            ),
          ),
        )
        .then((_) {
          if (mounted) mail.select(null);
        });
  }

  /// The page plus the compose window: a floating box bottom-right that can
  /// be minimised, or (Settings → Composer → Maximized) a large window.
  Widget _withCompose(BoxConstraints box, Widget page) {
    final draft = _draft;
    final sender = _draftSender;
    if (draft == null || sender == null) return page;
    final e = Eth.of(context);
    final max = settings.composer == ComposerSize.maximized && !_draftMinimized;
    final width = _draftMinimized
        ? 280.0
        : max
        ? (box.maxWidth - 120).clamp(320.0, 1100.0)
        : (box.maxWidth - 48).clamp(320.0, 560.0);
    // Minimised, it's a slim bar low enough to sit beside an open message's
    // Reply buttons, not over the email.
    final height = _draftMinimized
        ? 42.0
        : max
        ? box.maxHeight - 80
        : (box.maxHeight - 120).clamp(300.0, 620.0);
    final window = SizedBox(
      width: width,
      height: height,
      child: ClickShield(
        active: !_draftMinimized,
        child: Material(
          elevation: 24,
          shadowColor: Colors.black,
          color: e.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(_draftMinimized ? 21 : 18),
            side: BorderSide(color: e.border),
          ),
          child: Stack(
            children: [
              Offstage(
                offstage: _draftMinimized,
                child: ComposeScreen(
                  key: ValueKey(_draftGen),
                  senders: _senders,
                  sender: sender,
                  draft: draft,
                  onMinimize: () => setState(() => _draftMinimized = true),
                  onDone: (sent) {
                    setState(() => _draft = null);
                    if (sent) _sent();
                  },
                ),
              ),
              if (_draftMinimized)
                Positioned.fill(
                  child: ColoredBox(
                    color: e.surface2,
                    child: InkWell(
                      onTap: () => setState(() => _draftMinimized = false),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Row(
                          children: [
                            Icon(
                              Icons.edit_outlined,
                              size: 18,
                              color: e.inkSoft,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                draft.subject.isEmpty
                                    ? 'New message'
                                    : draft.subject,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: e.ink,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.open_in_full,
                              size: 18,
                              color: e.inkSoft,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    return Stack(
      children: [
        Positioned.fill(child: page),
        if (max)
          Positioned.fill(child: Center(child: window))
        else
          Positioned(
            right: 24,
            bottom: _draftMinimized ? 10 : 24,
            child: window,
          ),
      ],
    );
  }

  Widget _placeholder(Eth e, {required bool windowButtons}) => ColoredBox(
    color: e.surface,
    child: Column(
      children: [
        if (windowButtons)
          const WindowDragArea(
            child: SizedBox(
              height: 60,
              child: Row(children: [Spacer(), WindowButtons()]),
            ),
          ),
        Expanded(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.drafts_outlined, size: 52, color: e.inkMute),
                const SizedBox(height: 10),
                Text(
                  'Select a message to read it.',
                  style: TextStyle(color: e.inkSoft),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final e = Eth.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final pinned = w >= 760;
        final rail = pinned && _foldersCollapsed;
        final pane = w >= 900 ? settings.readingPane : ReadingPane.none;
        final right = pane == ReadingPane.right;
        final below = pane == ReadingPane.below;
        final folderWidth = rail ? 68.0 : (w >= 1200 ? 250.0 : 210.0);
        final listWidth = w >= 1300 ? 400.0 : 340.0;
        return ListenableBuilder(
          listenable: mail,
          builder: (context, _) {
            final folders = FolderList(
              mail: mail,
              rail: rail,
              onCompose: () {
                if (!pinned) Navigator.of(context).maybePop();
                _compose();
              },
              onSelected: () {
                if (!pinned) _scaffold.currentState?.closeDrawer();
              },
              header: pinned ? null : _drawerAccount(e),
              onSettings: pinned
                  ? null
                  : () {
                      _scaffold.currentState?.closeDrawer();
                      _settings();
                    },
            );
            final list = MessageList(
              mail: mail,
              onOpen: (m) => _open(m, pane != ReadingPane.none),
              onMenu: pinned
                  ? () => setState(() => _foldersCollapsed = !_foldersCollapsed)
                  : () => _scaffold.currentState?.openDrawer(),
              onSettings: _settings,
              accountButton: _accountButton(),
              inlineSearch: pinned,
              compact: settings.density == Density.compact,
              showWindowButtons: !right,
            );
            final selected = mail.selectedKey == null
                ? null
                : mail.byKey(mail.selectedKey!);
            Widget reader({required bool windowButtons}) => selected == null
                ? _placeholder(e, windowButtons: windowButtons)
                : MessagePane(
                    key: ValueKey(selected.key),
                    mail: mail,
                    summary: selected,
                    showWindowButtons: windowButtons,
                    blendEmails: settings.blendEmails,
                    onClose: () => mail.select(null),
                    onCompose: _composeFrom,
                  );

            final Widget content;
            if (right) {
              content = Row(
                children: [
                  SizedBox(width: listWidth, child: list),
                  VerticalDivider(width: 1, color: e.border),
                  Expanded(child: reader(windowButtons: true)),
                ],
              );
            } else if (below && selected == null) {
              // Nothing open yet: the list gets the full height.
              content = list;
            } else if (below) {
              content = Column(
                children: [
                  Expanded(flex: 2, child: list),
                  Divider(height: 1, color: e.border),
                  Expanded(flex: 3, child: reader(windowButtons: false)),
                ],
              );
            } else {
              content = list;
            }

            return Scaffold(
              key: _scaffold,
              drawer: pinned ? null : Drawer(width: 290, child: folders),
              floatingActionButton: pinned
                  ? null
                  : FloatingActionButton(
                      tooltip: 'Compose',
                      onPressed: () => _compose(),
                      child: const Icon(Icons.edit_outlined),
                    ),
              body: _withCompose(
                box,
                Row(
                  children: [
                    if (pinned) ...[
                      SizedBox(
                        width: folderWidth,
                        child: ColoredBox(color: e.surface, child: folders),
                      ),
                      VerticalDivider(width: 1, color: e.border),
                    ],
                    Expanded(child: content),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
