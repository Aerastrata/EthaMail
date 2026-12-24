import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'models.dart';
import 'storage.dart';

class ApiError implements Exception {
  final String message;
  final int status;
  final String? detail;
  ApiError(this.message, this.status, [this.detail]);
  @override
  String toString() => message;
}

class OutgoingAttachment {
  final String filename;
  final String contentType;
  final Uint8List bytes;
  OutgoingAttachment(this.filename, this.contentType, this.bytes);
}

const _tokenKey = 'ethamail.token';
const _rememberKey = 'ethamail.remember';
const _serverKey = 'ethamail.server';
const _baseKey = 'ethamail.apiBase';

/// Build-time override, e.g. `--dart-define=API_BASE=http://localhost:4000`
/// when running the web app from `flutter run` against a separate server.
const _apiBaseOverride = String.fromEnvironment('API_BASE');

/// Client for the EthaMail server's /api endpoints.
class Api {
  /// [id] separates each signed-in account's saved session and credentials.
  /// The first account uses the original, unsuffixed keys.
  Api(this._store, {this.id = ''});
  final Store _store;
  final String id;
  String _k(String key) => id.isEmpty ? key : '$key.$id';
  String? _token;
  ConnectPayload? _remembered;
  Future<bool>? _reconnecting;

  /// The website is served by the API server itself, so it talks to its own
  /// origin. Mobile apps need the server's address, entered on sign-in.
  static bool get needsServerAddress => !kIsWeb && _apiBaseOverride.isEmpty;

  String get base {
    if (_apiBaseOverride.isNotEmpty) return _apiBaseOverride;
    if (kIsWeb) return Uri.base.origin;
    return _store.get(_baseKey) ?? '';
  }

  String? get serverAddress => _store.get(_baseKey);

  Future<void> setServerAddress(String url) async {
    var u = url.trim();
    if (u.isEmpty) return;
    if (!u.startsWith('http://') && !u.startsWith('https://')) u = 'http://$u';
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    await _store.set(_baseKey, u);
  }

  Future<void> load() async {
    _token = await _store.getSecret(_k(_tokenKey));
    final r = await _store.getSecret(_k(_rememberKey));
    if (r != null) {
      try {
        _remembered = ConnectPayload.fromJson(
          jsonDecode(r) as Map<String, dynamic>,
        );
      } catch (_) {
        _remembered = null;
      }
    }
  }

  String? get token => _token;
  ConnectPayload? get remembered => _remembered;

  /// Non-secret server settings, kept after sign-out to pre-fill the form.
  Map<String, dynamic>? get savedServer {
    final s = _store.get(_serverKey);
    if (s == null) return null;
    try {
      return jsonDecode(s) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> _setToken(String? t) async {
    _token = t;
    await _store.setSecret(_k(_tokenKey), t);
  }

  Future<void> remember(ConnectPayload p) async {
    _remembered = p;
    await _store.setSecret(_k(_rememberKey), jsonEncode(p.toJson()));
    final server = Map<String, dynamic>.from(p.toJson())
      ..remove('password')
      ..remove('verifySmtp');
    await _store.set(_serverKey, jsonEncode(server));
  }

  Future<void> forget() async {
    _remembered = null;
    await _store.setSecret(_k(_rememberKey), null);
    await _setToken(null);
  }

  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    if (_token != null) 'Authorization': 'Bearer $_token',
  };

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('$base/api$path').replace(queryParameters: query);

  /// Re-establish a session from remembered credentials after the server
  /// dropped ours (it keeps sessions in memory, so a restart clears them).
  Future<bool> _tryReconnect() {
    final r = _remembered;
    if (r == null) return Future.value(false);
    return _reconnecting ??= () async {
      try {
        final res = await http.post(
          _uri('/connect'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(r.toJson()),
        );
        if (res.statusCode != 200) return false;
        final j = jsonDecode(res.body) as Map<String, dynamic>;
        await _setToken(j['token'] as String?);
        return _token != null;
      } catch (_) {
        return false;
      } finally {
        _reconnecting = null;
      }
    }();
  }

  Future<http.Response> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    bool retried = false,
  }) async {
    final req = http.Request(method, _uri(path, query))
      ..headers.addAll(_headers);
    if (body != null) req.body = jsonEncode(body);
    late http.Response res;
    try {
      res = await http.Response.fromStream(await req.send());
    } catch (e) {
      throw ApiError("Can't reach the EthaMail server.", 0, e.toString());
    }
    if (res.statusCode == 401 &&
        !retried &&
        path != '/connect' &&
        _remembered != null) {
      if (await _tryReconnect()) {
        return _send(method, path, query: query, body: body, retried: true);
      }
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      String? error, detail;
      try {
        final j = jsonDecode(res.body) as Map<String, dynamic>;
        error = j['error'] as String?;
        detail = j['detail'] as String?;
      } catch (_) {}
      throw ApiError(
        error ?? 'Request failed (${res.statusCode})',
        res.statusCode,
        detail,
      );
    }
    return res;
  }

  Future<Map<String, dynamic>> _json(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
  }) async {
    final res = await _send(method, path, query: query, body: body);
    return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  }

  Future<Account> connect(ConnectPayload p) async {
    final j = await _json('POST', '/connect', body: p.toJson());
    await _setToken(j['token'] as String);
    final a = j['account'] as Map<String, dynamic>;
    return Account(a['email'] as String, a['displayName'] as String?);
  }

  Future<void> logout() async {
    try {
      await _send('POST', '/logout', retried: true);
    } catch (_) {}
    await forget();
  }

  Future<Account> me() async {
    final j = await _json('GET', '/me');
    return Account(j['email'] as String, j['displayName'] as String?);
  }

  /// Bytes the mailbox uses on the mail server.
  Future<int> usage() async {
    final j = await _json('GET', '/usage');
    return (j['used'] as num).toInt();
  }

  Future<List<Mailbox>> mailboxes() async {
    final j = await _json('GET', '/mailboxes');
    return (j['mailboxes'] as List)
        .map((e) => Mailbox.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<({List<MessageSummary> messages, int total})> _list(
    Map<String, dynamic> j,
  ) async => (
    messages: (j['messages'] as List)
        .map((e) => MessageSummary.fromJson(e as Map<String, dynamic>))
        .toList(),
    total: (j['total'] as num).toInt(),
  );

  Future<({List<MessageSummary> messages, int total})> messages(
    String mailbox, {
    int page = 0,
  }) async => _list(
    await _json(
      'GET',
      '/messages',
      query: {'mailbox': mailbox, 'page': '$page'},
    ),
  );

  Future<({List<MessageSummary> messages, int total})> search(
    String mailbox,
    String q,
  ) async =>
      _list(await _json('GET', '/search', query: {'mailbox': mailbox, 'q': q}));

  Future<MessageDetail> message(int uid, String mailbox) async =>
      MessageDetail.fromJson(
        await _json('GET', '/messages/$uid', query: {'mailbox': mailbox}),
      );

  Future<Uint8List> attachment(int uid, String mailbox, int index) async {
    final res = await _send(
      'GET',
      '/messages/$uid/attachments/$index',
      query: {'mailbox': mailbox},
    );
    return res.bodyBytes;
  }

  /// A sender's company logo, or null when there is none.
  Future<Uint8List?> logo(String domain) async {
    final res = await _send('GET', '/logo', query: {'domain': domain});
    return res.statusCode == 200 && res.bodyBytes.isNotEmpty
        ? res.bodyBytes
        : null;
  }

  Future<void> flag(int uid, String mailbox, String flag, bool add) => _json(
    'POST',
    '/messages/$uid/flag',
    body: {'mailbox': mailbox, 'flag': flag, 'add': add},
  );

  Future<void> move(int uid, String mailbox, String target) => _json(
    'POST',
    '/messages/$uid/move',
    body: {'mailbox': mailbox, 'target': target},
  );

  Future<void> send({
    required String to,
    String? cc,
    String? bcc,
    required String subject,
    required String text,
    String? html,
    String? inReplyTo,
    String? references,
    List<OutgoingAttachment> attachments = const [],
  }) => _json(
    'POST',
    '/send',
    body: {
      'to': to,
      if (cc != null && cc.isNotEmpty) 'cc': cc,
      if (bcc != null && bcc.isNotEmpty) 'bcc': bcc,
      'subject': subject,
      'text': text,
      'html': ?html,
      'inReplyTo': ?inReplyTo,
      'references': ?references,
      if (attachments.isNotEmpty)
        'attachments': [
          for (final a in attachments)
            {
              'filename': a.filename,
              'contentType': a.contentType,
              'content': base64Encode(a.bytes),
            },
        ],
    },
  );
}
