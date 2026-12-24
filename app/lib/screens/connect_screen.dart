import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../providers.dart';
import '../theme.dart';
import '../widgets/logo.dart';
import '../widgets/window_bar.dart';

/// Sign in with any IMAP/SMTP account. Known providers fill in the servers.
class ConnectScreen extends StatefulWidget {
  const ConnectScreen({
    super.key,
    required this.api,
    required this.onConnected,
    this.editing,
    this.onCancel,
    this.prefill = true,
  });
  final Api api;
  final void Function(Account) onConnected;

  /// Change an existing account's server settings: the form starts filled in
  /// (password included) and saves instead of signing in fresh.
  final ConnectPayload? editing;

  /// Shows a back button (adding another account, editing settings).
  final VoidCallback? onCancel;

  /// Start from the last-used server settings (off when adding an account).
  final bool prefill;

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  final _server = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  final _user = TextEditingController();
  final _imapHost = TextEditingController();
  final _imapPort = TextEditingController(text: '993');
  final _smtpHost = TextEditingController();
  final _smtpPort = TextEditingController(text: '465');
  bool _imapSecure = true;
  bool _smtpSecure = true;
  bool _verifySmtp = true;
  bool _advanced = false;
  bool _busy = false;
  bool _obscure = true;
  String? _error;
  String? _detail;
  ProviderPreset? _preset;
  bool _hostsTouched = false;

  @override
  void initState() {
    super.initState();
    _server.text = widget.api.serverAddress ?? 'https://ethamail.com';
    final s = widget.editing != null
        ? widget.editing!.toJson()
        : widget.prefill
        ? widget.api.savedServer
        : null;
    if (widget.editing != null) {
      _password.text = widget.editing!.password;
      _advanced = true;
    }
    if (s != null) {
      _email.text = (s['email'] as String?) ?? '';
      _name.text = (s['displayName'] as String?) ?? '';
      _user.text = (s['user'] as String?) ?? '';
      _imapHost.text = (s['imapHost'] as String?) ?? '';
      _imapPort.text = '${s['imapPort'] ?? 993}';
      _imapSecure = s['imapSecure'] != false;
      _smtpHost.text = (s['smtpHost'] as String?) ?? '';
      _smtpPort.text = '${s['smtpPort'] ?? 465}';
      _smtpSecure = s['smtpSecure'] != false;
      _hostsTouched = true;
    }
  }

  @override
  void dispose() {
    for (final c in [
      _server,
      _email,
      _password,
      _name,
      _user,
      _imapHost,
      _imapPort,
      _smtpHost,
      _smtpPort,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _apply(ProviderPreset p) {
    setState(() {
      _preset = p;
      _imapHost.text = p.imapHost;
      _imapPort.text = '${p.imapPort}';
      _imapSecure = p.imapSecure;
      _smtpHost.text = p.smtpHost;
      _smtpPort.text = '${p.smtpPort}';
      _smtpSecure = p.smtpSecure;
    });
  }

  void _onEmail(String v) {
    final p = presetForEmail(v);
    if (p != null && (p != _preset) && !_hostsTouched) {
      _apply(p);
    } else if (p == null && !_hostsTouched && v.contains('@')) {
      // Guess the usual imap./smtp. names for custom domains.
      final domain = v.split('@').last;
      if (domain.contains('.')) {
        setState(() {
          _preset = null;
          _imapHost.text = 'imap.$domain';
          _smtpHost.text = 'smtp.$domain';
        });
      }
    }
  }

  Future<void> _connect() async {
    setState(() {
      _error = null;
      _detail = null;
    });
    if (Api.needsServerAddress && _server.text.trim().isEmpty) {
      setState(() => _error = 'Enter the address of your EthaMail server.');
      return;
    }
    if (_email.text.trim().isEmpty || _password.text.isEmpty) {
      setState(() => _error = 'Enter your email address and password.');
      return;
    }
    if (_imapHost.text.trim().isEmpty || _smtpHost.text.trim().isEmpty) {
      setState(() {
        _advanced = true;
        _error = 'Enter the IMAP and SMTP servers for this account.';
      });
      return;
    }
    final payload = ConnectPayload(
      email: _email.text.trim(),
      displayName: _name.text.trim(),
      imapHost: _imapHost.text.trim(),
      imapPort: int.tryParse(_imapPort.text.trim()) ?? 993,
      imapSecure: _imapSecure,
      smtpHost: _smtpHost.text.trim(),
      smtpPort: int.tryParse(_smtpPort.text.trim()) ?? 465,
      smtpSecure: _smtpSecure,
      user: _user.text.trim(),
      password: _password.text,
      verifySmtp: _verifySmtp,
    );
    setState(() => _busy = true);
    try {
      if (Api.needsServerAddress) {
        await widget.api.setServerAddress(_server.text);
      }
      final account = await widget.api.connect(payload);
      await widget.api.remember(payload);
      widget.onConnected(account);
    } on ApiError catch (e) {
      setState(() {
        _error = e.message;
        _detail = e.detail;
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = Eth.of(context);
    return Scaffold(
      body: Stack(
        children: [
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: EthMark(size: 48)),
                      const SizedBox(height: 12),
                      Text(
                        widget.editing != null
                            ? 'Server settings'
                            : widget.onCancel != null
                            ? 'Add an account'
                            : 'Sign in to EthaMail',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: e.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.editing != null
                            ? 'Change how EthaMail reaches ${widget.editing!.email}.'
                            : 'Use any email account with IMAP and SMTP.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: e.inkSoft),
                      ),
                      const SizedBox(height: 24),
                      if (Api.needsServerAddress) ...[
                        TextField(
                          controller: _server,
                          keyboardType: TextInputType.url,
                          decoration: const InputDecoration(
                            labelText: 'EthaMail server',
                            hintText: 'e.g. https://ethamail.com',
                            prefixIcon: Icon(Icons.dns_outlined),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final p in providers)
                            ChoiceChip(
                              label: Text(p.label),
                              selected: _preset?.id == p.id,
                              onSelected: (_) {
                                _hostsTouched = false;
                                _apply(p);
                              },
                            ),
                        ],
                      ),
                      if (_preset?.hint != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            _preset!.hint!,
                            style: TextStyle(color: e.inkMute, fontSize: 12.5),
                          ),
                        ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        onChanged: _onEmail,
                        decoration: const InputDecoration(
                          labelText: 'Email address',
                          prefixIcon: Icon(Icons.alternate_email),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _password,
                        obscureText: _obscure,
                        autofillHints: const [AutofillHints.password],
                        onSubmitted: (_) => _connect(),
                        decoration: InputDecoration(
                          labelText: 'Password or app password',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscure
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () =>
                              setState(() => _advanced = !_advanced),
                          icon: Icon(
                            _advanced ? Icons.expand_less : Icons.expand_more,
                          ),
                          label: const Text('Server settings'),
                        ),
                      ),
                      if (_advanced) ..._advancedFields(),
                      if (_error != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _error!,
                          style: const TextStyle(color: Color(0xFFE5534B)),
                        ),
                        if (_detail != null)
                          Text(
                            _detail!,
                            style: TextStyle(color: e.inkMute, fontSize: 12),
                          ),
                      ],
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _busy ? null : _connect,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: _busy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                widget.editing != null ? 'Save' : 'Connect',
                                style: TextStyle(fontSize: 15.5),
                              ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Your password is sent only to your EthaMail server and kept on this device so you stay signed in.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: e.inkMute, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 52,
            child: WindowDragArea(
              child: Row(
                children: [
                  if (widget.onCancel != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: IconButton(
                        tooltip: 'Back',
                        icon: const Icon(Icons.arrow_back),
                        onPressed: widget.onCancel,
                      ),
                    ),
                  const Spacer(),
                  const WindowButtons(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _advancedFields() {
    Widget hostRow(
      String label,
      TextEditingController host,
      TextEditingController port,
      bool secure,
      ValueChanged<bool> onSecure,
    ) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: TextField(
              controller: host,
              onChanged: (_) => _hostsTouched = true,
              decoration: InputDecoration(labelText: '$label server'),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 76,
            child: TextField(
              controller: port,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Port'),
            ),
          ),
          const SizedBox(width: 4),
          Column(
            children: [
              const Text('SSL', style: TextStyle(fontSize: 11)),
              Switch(value: secure, onChanged: onSecure),
            ],
          ),
        ],
      ),
    );

    return [
      TextField(
        controller: _name,
        decoration: const InputDecoration(labelText: 'Your name (optional)'),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _user,
        decoration: const InputDecoration(
          labelText: 'Username (if not your email)',
        ),
      ),
      const SizedBox(height: 12),
      hostRow(
        'IMAP',
        _imapHost,
        _imapPort,
        _imapSecure,
        (v) => setState(() => _imapSecure = v),
      ),
      hostRow(
        'SMTP',
        _smtpHost,
        _smtpPort,
        _smtpSecure,
        (v) => setState(() => _smtpSecure = v),
      ),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        value: _verifySmtp,
        onChanged: (v) => setState(() => _verifySmtp = v ?? true),
        title: const Text('Check sending works too'),
        controlAffinity: ListTileControlAffinity.leading,
      ),
    ];
  }
}
