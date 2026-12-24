import 'package:flutter/material.dart';

import '../accounts.dart';
import '../format.dart';
import '../mail_controller.dart';
import '../theme.dart';
import '../widgets/avatar.dart';
import '../widgets/click_shield.dart';
import 'account_screen.dart';
import 'connect_screen.dart';

/// Add an account: sign in on its own page, then switch to it.
Future<void> addAccount(BuildContext context, Accounts accounts) {
  final api = accounts.newApi();
  return Navigator.of(context).push(
    MaterialPageRoute(
      builder: (c) => ConnectScreen(
        api: api,
        prefill: false,
        onCancel: () => Navigator.pop(c),
        onConnected: (a) {
          Navigator.pop(c);
          accounts.add(api, a);
        },
      ),
    ),
  );
}

/// The account card under your picture: who you're signed in as, your other
/// accounts, the combined inbox, adding accounts and signing out.
Future<void> showAccountCard(
  BuildContext context, {
  required Accounts accounts,
  required MailController mail,
  Rect? anchor,
}) {
  final size = MediaQuery.sizeOf(context);
  // Open just under the picture that was clicked, kept on screen.
  final top = anchor == null ? 56.0 : anchor.bottom + 8;
  final right = anchor == null
      ? 12.0
      : (size.width - anchor.right).clamp(8.0, size.width);
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close account card',
    barrierColor: Colors.black26,
    transitionDuration: const Duration(milliseconds: 140),
    pageBuilder: (c, _, _) => Stack(
      children: [
        Positioned(
          top: top,
          right: right,
          left: 8,
          bottom: 8,
          child: Align(
            alignment: Alignment.topRight,
            child: ClickShield(
              child: _AccountCard(accounts: accounts, mail: mail),
            ),
          ),
        ),
      ],
    ),
    transitionBuilder: (c, anim, _, child) => FadeTransition(
      opacity: anim,
      child: ScaleTransition(
        alignment: Alignment.topRight,
        scale: Tween(begin: 0.96, end: 1.0).animate(anim),
        child: child,
      ),
    ),
  );
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.accounts, required this.mail});
  final Accounts accounts;
  final MailController mail;

  @override
  Widget build(BuildContext context) {
    final e = Eth.of(context);
    final accent = Theme.of(context).colorScheme.primary;
    return ListenableBuilder(
      listenable: accounts,
      builder: (context, _) {
        final combined = accounts.combined;
        final me = combined ? null : accounts.byId(accounts.current);
        final others = accounts.sources.where((s) => s != me).toList();
        final used = combined ? null : mail.used[me?.id];

        Widget row({
          required Widget leading,
          required String title,
          String? subtitle,
          Widget? trailing,
          required VoidCallback onTap,
        }) => InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            child: Row(
              children: [
                leading,
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          color: e.ink,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, color: e.inkMute),
                        ),
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        );

        return Material(
          color: e.raised,
          elevation: 12,
          shadowColor: Colors.black,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: e.border),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.topRight,
                    child: IconButton(
                      tooltip: 'Close',
                      icon: const Icon(Icons.close, size: 20),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  // Who you are.
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 18),
                    child: Column(
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            combined
                                ? AllAccountsAvatar([
                                    for (final s in accounts.sources) s.profile,
                                  ], size: 76)
                                : ProfileAvatar(me?.profile, size: 76),
                            if (me != null)
                              Positioned(
                                right: -4,
                                bottom: -4,
                                child: Material(
                                  color: e.surface2,
                                  shape: CircleBorder(
                                    side: BorderSide(color: e.border),
                                  ),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: () => _manage(context, me),
                                    child: Padding(
                                      padding: const EdgeInsets.all(6),
                                      child: Icon(
                                        Icons.edit_outlined,
                                        size: 16,
                                        color: e.inkSoft,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          combined ? 'All inboxes' : me?.profile.label ?? '',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w500,
                            color: e.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        if (combined || me?.profile.label != me?.email)
                          Text(
                            combined
                                ? '${accounts.sources.length} accounts in one inbox'
                                : me?.email ?? '',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: e.inkSoft),
                          ),
                        if (used != null && me != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            '${formatSize(used)} of ${_gb(me.profile.limitGb)} used',
                            style: TextStyle(fontSize: 12, color: e.inkMute),
                          ),
                        ],
                        if (me != null) ...[
                          const SizedBox(height: 14),
                          OutlinedButton(
                            onPressed: () => _manage(context, me),
                            style: OutlinedButton.styleFrom(
                              shape: const StadiumBorder(),
                            ),
                            child: const Text('Manage account'),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Divider(height: 1, color: e.border),
                  // Switch.
                  if (accounts.sources.length > 1 && !combined)
                    row(
                      leading: AllAccountsAvatar([
                        for (final s in accounts.sources) s.profile,
                      ], size: 34),
                      title: 'All inboxes',
                      subtitle: 'Every account in one inbox',
                      onTap: () {
                        Navigator.pop(context);
                        accounts.switchTo(Accounts.allId);
                      },
                    ),
                  for (final s in others)
                    row(
                      leading: ProfileAvatar(s.profile, size: 34),
                      title: s.profile.label,
                      subtitle: s.online
                          ? (s.profile.label == s.email ? null : s.email)
                          : '${s.email} · not signed in',
                      trailing: combined
                          ? Icon(Icons.chevron_right, color: e.inkMute)
                          : null,
                      onTap: () {
                        Navigator.pop(context);
                        accounts.switchTo(s.id);
                      },
                    ),
                  row(
                    leading: SizedBox.square(
                      dimension: 34,
                      child: Icon(
                        Icons.person_add_alt_1_outlined,
                        color: accent,
                      ),
                    ),
                    title: 'Add another account',
                    onTap: () {
                      Navigator.pop(context);
                      addAccount(context, accounts);
                    },
                  ),
                  Divider(height: 1, color: e.border),
                  row(
                    leading: SizedBox.square(
                      dimension: 34,
                      child: Icon(Icons.logout, color: e.inkSoft),
                    ),
                    title: combined
                        ? 'Sign out of all accounts'
                        : 'Sign out of ${me?.email ?? 'this account'}',
                    onTap: () => _signOut(context, me),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static String _gb(double gb) =>
      gb == gb.roundToDouble() ? '${gb.toInt()} GB' : '$gb GB';

  void _manage(BuildContext context, Source s) {
    Navigator.pop(context);
    openAccountScreen(context, accounts: accounts, source: s);
  }

  Future<void> _signOut(BuildContext context, Source? s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => ClickShield(
        child: AlertDialog(
          title: Text(
            s == null ? 'Sign out of all accounts?' : 'Sign out of ${s.email}?',
          ),
          content: const Text(
            'Its saved sign-in is removed from this device. Your mail stays '
            'on your mail server.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Sign out'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    Navigator.pop(context);
    if (s == null) {
      await accounts.removeAll();
    } else {
      await accounts.remove(s);
    }
  }
}
