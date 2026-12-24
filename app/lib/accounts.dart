import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'api.dart';
import 'models.dart';
import 'storage.dart';

/// How you appear and what you've set for one account. Kept on this device.
class Profile {
  Profile({
    required this.id,
    required this.email,
    this.name,
    this.photo,
    this.limitGb = 5,
  });
  final String id;
  String email;

  /// Your name as shown in EthaMail and on mail you send.
  String? name;

  /// Profile picture (PNG/JPEG bytes), or null for initials.
  Uint8List? photo;

  /// Mailbox plan size for the storage bar.
  double limitGb;

  String get label => (name?.trim().isNotEmpty ?? false) ? name!.trim() : email;

  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'name': ?name,
    if (photo != null) 'photo': base64Encode(photo!),
    'limitGb': limitGb,
  };

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
    id: j['id'] as String? ?? '',
    email: j['email'] as String? ?? '',
    name: j['name'] as String?,
    photo: j['photo'] is String ? base64Decode(j['photo'] as String) : null,
    limitGb: (j['limitGb'] as num?)?.toDouble() ?? 5,
  );
}

/// One signed-in account: its profile, its connection to the EthaMail server,
/// and whether that connection is working.
class Source {
  Source(this.profile, this.api);
  final Profile profile;
  final Api api;

  /// Set once signed in; null while signing in or after it failed.
  Account? account;
  bool get online => account != null;
  String get id => profile.id;
  String get email => account?.email ?? profile.email;
}

/// Every account added on this device, and which one is being viewed:
/// one account, or all of them in one combined inbox ([allId]).
class Accounts extends ChangeNotifier {
  Accounts(this._store);
  final Store _store;
  static const allId = '*';
  static const _listKey = 'ethamail.accounts';
  static const _currentKey = 'ethamail.currentAccount';

  final List<Source> sources = [];
  String current = '';

  bool get isEmpty => sources.isEmpty;
  bool get combined => current == allId && sources.length > 1;

  /// The accounts on screen now.
  List<Source> get viewing => combined
      ? sources.where((s) => s.online).toList()
      : sources.where((s) => s.id == current && s.online).toList();

  Source? byId(String id) {
    for (final s in sources) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// The account a new message is sent from by default.
  Source? get primary =>
      byId(current) ?? (sources.isEmpty ? null : sources.first);

  /// Load saved accounts and sign each back in. The account from before
  /// multi-account support (if any) becomes the first, with no re-sign-in.
  Future<void> restore() async {
    final raw = _store.get(_listKey);
    var profiles = <Profile>[];
    if (raw != null) {
      try {
        profiles = (jsonDecode(raw) as List)
            .map((e) => Profile.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}
    }
    if (profiles.isEmpty) {
      final legacy = Api(_store);
      await legacy.load();
      if (legacy.remembered != null || legacy.token != null) {
        profiles = [
          Profile(
            id: '',
            email: legacy.remembered?.email ?? '',
            // The storage limit used to be one app-wide setting.
            limitGb:
                double.tryParse(_store.get('ethamail.storageLimitGb') ?? '') ??
                5,
          ),
        ];
      }
    }
    for (final p in profiles) {
      final api = Api(_store, id: p.id);
      await api.load();
      sources.add(Source(p, api));
    }
    current =
        _store.get(_currentKey) ?? (sources.isEmpty ? '' : sources.first.id);
    if (current != allId && byId(current) == null && sources.isNotEmpty) {
      current = sources.first.id;
    }
    await Future.wait(sources.map(_signIn));
    await _save();
    notifyListeners();
  }

  Future<void> _signIn(Source s) async {
    final api = s.api;
    try {
      if (api.remembered != null) {
        s.account = await api.connect(api.remembered!);
      } else if (api.token != null) {
        s.account = await api.me();
      }
      if (s.account != null) s.profile.email = s.account!.email;
    } catch (_) {
      s.account = null;
    }
  }

  /// Sign a stored account in again (after a failure).
  Future<bool> retry(Source s) async {
    await _signIn(s);
    notifyListeners();
    return s.online;
  }

  /// A fresh [Api] for an account about to be added.
  Api newApi() {
    // Reuse an id slot from a removed account is never needed: ids are unique.
    final id = sources.isEmpty && byId('') == null
        ? ''
        : 'a${DateTime.now().millisecondsSinceEpoch}';
    return Api(_store, id: id);
  }

  /// Add a just-signed-in account (or refresh it if already added) and
  /// switch to it.
  Future<Source> add(Api api, Account account) async {
    for (final s in sources) {
      if (s.email.toLowerCase() == account.email.toLowerCase() &&
          s.api.id != api.id) {
        // Same mailbox added twice: keep the new sign-in, drop the old one.
        await s.api.logout();
        sources.remove(s);
        break;
      }
    }
    var src = byId(api.id);
    if (src == null) {
      src = Source(
        Profile(id: api.id, email: account.email, name: account.displayName),
        api,
      );
      sources.add(src);
    }
    src.account = account;
    current = src.id;
    await _save();
    notifyListeners();
    return src;
  }

  Future<void> switchTo(String id) async {
    current = id;
    await _save();
    notifyListeners();
  }

  /// Sign out of one account and remove it from this device.
  Future<void> remove(Source s) async {
    await s.api.logout();
    sources.remove(s);
    if (current == s.id || (current == allId && sources.length < 2)) {
      current = sources.isEmpty ? '' : sources.first.id;
    }
    await _save();
    notifyListeners();
  }

  Future<void> removeAll() async {
    for (final s in [...sources]) {
      await s.api.logout();
    }
    sources.clear();
    current = '';
    await _save();
    notifyListeners();
  }

  /// Save profile edits (name, picture, storage limit).
  Future<void> saveProfile() async {
    await _save();
    notifyListeners();
  }

  Future<void> _save() async {
    await _store.set(
      _listKey,
      jsonEncode([for (final s in sources) s.profile.toJson()]),
    );
    await _store.set(_currentKey, current);
  }
}
