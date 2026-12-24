import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../accounts.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/avatar.dart';
import '../widgets/click_shield.dart';
import '../widgets/window_bar.dart';
import 'connect_screen.dart';

/// Manage one account: picture, name, storage limit, server settings.
Future<void> openAccountScreen(
  BuildContext context, {
  required Accounts accounts,
  required Source source,
}) {
  final wide = MediaQuery.sizeOf(context).width >= 760;
  final screen = AccountScreen(accounts: accounts, source: source);
  if (!wide) {
    return Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => screen));
  }
  return showDialog(
    context: context,
    builder: (c) => ClickShield(
      child: Dialog(
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 720),
          child: screen,
        ),
      ),
    ),
  );
}

class AccountScreen extends StatefulWidget {
  const AccountScreen({
    super.key,
    required this.accounts,
    required this.source,
  });
  final Accounts accounts;
  final Source source;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  Profile get p => widget.source.profile;
  late final _name = TextEditingController(
    text: p.name ?? widget.source.account?.displayName ?? '',
  );
  late final _limit = TextEditingController(text: _gb(p.limitGb));
  bool _saving = false;
  String? _message;

  static String _gb(double gb) =>
      gb == gb.roundToDouble() ? '${gb.toInt()}' : '$gb';

  @override
  void dispose() {
    _name.dispose();
    _limit.dispose();
    super.dispose();
  }

  /// Pick a picture and shrink it to a 256px square-ish thumbnail.
  Future<void> _pickPhoto() async {
    final files = await FilePicker.pickFiles(type: FileType.image);
    if (files.isEmpty) return;
    try {
      final bytes = await files.first.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 256);
      final frame = await codec.getNextFrame();
      final png = await frame.image.toByteData(format: ui.ImageByteFormat.png);
      if (png == null) throw Exception();
      p.photo = png.buffer.asUint8List();
      await widget.accounts.saveProfile();
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => _message = "That picture couldn't be read.");
    }
  }

  Future<void> _removePhoto() async {
    p.photo = null;
    await widget.accounts.saveProfile();
    if (mounted) setState(() {});
  }

  /// Save the name (also used on mail you send) and storage limit.
  Future<void> _save() async {
    setState(() {
      _saving = true;
      _message = null;
    });
    final name = _name.text.trim();
    final limit = double.tryParse(_limit.text.trim());
    if (limit != null && limit > 0) p.limitGb = limit;
    final changedName = name != (p.name ?? '');
    p.name = name.isEmpty ? null : name;
    try {
      final api = widget.source.api;
      final r = api.remembered;
      if (changedName && r != null) {
        // Sign in again with the new name so outgoing mail uses it.
        final updated = ConnectPayload.fromJson({
          ...r.toJson(),
          'displayName': name,
          'verifySmtp': false,
        });
        final account = await api.connect(updated);
        await api.remember(updated);
        widget.source.account = account;
      }
      await widget.accounts.saveProfile();
      if (mounted) setState(() => _message = 'Saved.');
    } catch (e) {
      if (mounted) setState(() => _message = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _serverSettings() {
    final s = widget.source;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (c) => ConnectScreen(
          api: s.api,
          editing: s.api.remembered,
          onCancel: () => Navigator.pop(c),
          onConnected: (a) {
            Navigator.pop(c);
            widget.accounts.add(s.api, a);
            if (mounted) setState(() => _message = 'Server settings saved.');
          },
        ),
      ),
    );
  }

  Future<void> _remove() async {
    final s = widget.source;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => ClickShield(
        child: AlertDialog(
          title: Text('Remove ${s.email}?'),
          content: const Text(
            'EthaMail signs out of it and forgets it on this device. Your mail '
            'stays on your mail server.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Remove'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    Navigator.of(context).pop();
    await widget.accounts.remove(s);
  }

  @override
  Widget build(BuildContext context) {
    final e = Eth.of(context);
    final s = widget.source;
    Widget label(String t) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        t,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: e.inkSoft,
        ),
      ),
    );
    return Scaffold(
      backgroundColor: e.surface,
      appBar: AppBar(
        backgroundColor: e.surface,
        title: const Text('Manage account'),
        flexibleSpace: const WindowDragArea(child: SizedBox.expand()),
        actions: [
          IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.pop(context),
          ),
          const SizedBox(width: 6),
        ],
        automaticallyImplyLeading: false,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
        children: [
          Center(child: ProfileAvatar(p, size: 96)),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton.icon(
                onPressed: _pickPhoto,
                icon: const Icon(Icons.photo_camera_outlined, size: 18),
                label: Text(p.photo == null ? 'Add picture' : 'Change picture'),
              ),
              if (p.photo != null)
                TextButton(
                  onPressed: _removePhoto,
                  child: const Text('Remove'),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Center(
            child: Text(s.email, style: TextStyle(color: e.inkSoft)),
          ),
          const SizedBox(height: 22),
          label('Your name'),
          TextField(
            controller: _name,
            decoration: const InputDecoration(
              hintText: 'Shown to people you email',
            ),
          ),
          const SizedBox(height: 16),
          label('Storage limit'),
          TextField(
            controller: _limit,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              suffixText: 'GB',
              hintText: 'Your mailbox plan size',
            ),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Save'),
          ),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                _message!,
                textAlign: TextAlign.center,
                style: TextStyle(color: e.inkSoft),
              ),
            ),
          const SizedBox(height: 22),
          Divider(color: e.border),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.dns_outlined),
            title: const Text('Server settings'),
            subtitle: Text(
              s.api.remembered == null
                  ? 'IMAP and SMTP servers, username, password'
                  : '${s.api.remembered!.imapHost} · ${s.api.remembered!.smtpHost}',
              style: TextStyle(color: e.inkMute),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: _serverSettings,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(
              Icons.person_remove_outlined,
              color: Color(0xFFE5534B),
            ),
            title: const Text(
              'Remove this account',
              style: TextStyle(color: Color(0xFFE5534B)),
            ),
            onTap: _remove,
          ),
        ],
      ),
    );
  }
}
