import 'package:flutter/material.dart';

import 'accounts.dart';
import 'mail_controller.dart';
import 'screens/connect_screen.dart';
import 'screens/mail_screen.dart';
import 'settings.dart';
import 'storage.dart';
import 'theme.dart';
import 'widgets/avatar.dart';
import 'widgets/window_bar.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await Store.open();
  final accounts = Accounts(store);
  SenderLogos.apiOf = () => accounts.primary?.api;
  runApp(EthaMailApp(accounts: accounts, settings: AppSettings(store)));
}

class EthaMailApp extends StatefulWidget {
  const EthaMailApp({
    super.key,
    required this.accounts,
    required this.settings,
  });
  final Accounts accounts;
  final AppSettings settings;

  @override
  State<EthaMailApp> createState() => _EthaMailAppState();
}

class _EthaMailAppState extends State<EthaMailApp> {
  bool _ready = false;
  MailController? _mail;
  String _mailFor = '';

  Accounts get accounts => widget.accounts;

  @override
  void initState() {
    super.initState();
    accounts.addListener(_sync);
    accounts.restore().whenComplete(() => setState(() => _ready = true));
  }

  @override
  void dispose() {
    accounts.removeListener(_sync);
    super.dispose();
  }

  /// A new mail view whenever the accounts on screen change.
  void _sync() {
    final viewing = accounts.viewing;
    final key = [accounts.current, ...viewing.map((s) => s.id)].join(',');
    if (key == _mailFor && (_mail != null) == viewing.isNotEmpty) {
      setState(() {});
      return;
    }
    final old = _mail;
    setState(() {
      _mailFor = key;
      _mail = viewing.isEmpty ? null : MailController(accounts);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) => MaterialApp(
        title: 'EthaMail',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(
          s.themeFor(Brightness.light),
          originalLogo: s.originalLogo,
        ),
        darkTheme: buildTheme(
          s.themeFor(Brightness.dark),
          originalLogo: s.originalLogo,
        ),
        themeMode: s.themeMode,
        home: !_ready
            ? const Scaffold(body: Center(child: CircularProgressIndicator()))
            : accounts.isEmpty
            ? Builder(
                builder: (context) {
                  final api = accounts.newApi();
                  return ConnectScreen(
                    api: api,
                    onConnected: (a) => accounts.add(api, a),
                  );
                },
              )
            : _mail == null
            ? _SignInTrouble(accounts: accounts)
            : MailScreen(
                key: ObjectKey(_mail),
                mail: _mail!,
                accounts: accounts,
                settings: s,
              ),
      ),
    );
  }
}

/// The account on screen couldn't sign in (server unreachable, password
/// changed…): retry, fix its settings, or switch to another account.
class _SignInTrouble extends StatefulWidget {
  const _SignInTrouble({required this.accounts});
  final Accounts accounts;

  @override
  State<_SignInTrouble> createState() => _SignInTroubleState();
}

class _SignInTroubleState extends State<_SignInTrouble> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final e = Eth.of(context);
    final a = widget.accounts;
    final stuck = a.combined ? a.sources : [?a.byId(a.current)];
    final others = a.sources.where((s) => !stuck.contains(s) && s.online);
    return Scaffold(
      body: Stack(
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(Icons.cloud_off_outlined, size: 44, color: e.inkMute),
                    const SizedBox(height: 14),
                    Text(
                      "Couldn't sign in",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: e.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      stuck.map((s) => s.email).join(', '),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: e.inkSoft),
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () async {
                              setState(() => _busy = true);
                              for (final s in stuck) {
                                await a.retry(s);
                              }
                              if (mounted) setState(() => _busy = false);
                            },
                      child: Text(_busy ? 'Trying…' : 'Try again'),
                    ),
                    for (final s in stuck)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (c) => ConnectScreen(
                                api: s.api,
                                editing: s.api.remembered,
                                onCancel: () => Navigator.pop(c),
                                onConnected: (acc) {
                                  Navigator.pop(c);
                                  a.add(s.api, acc);
                                },
                              ),
                            ),
                          ),
                          child: Text('Sign in to ${s.email} again'),
                        ),
                      ),
                    for (final s in others)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: TextButton(
                          onPressed: () => a.switchTo(s.id),
                          child: Text('Switch to ${s.email}'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 52,
            child: WindowDragArea(
              child: Row(children: [Spacer(), WindowButtons()]),
            ),
          ),
        ],
      ),
    );
  }
}
