import 'package:flutter/foundation.dart';

import 'accounts.dart';
import 'api.dart';
import 'models.dart';

/// A folder as shown in the sidebar. In a combined inbox one folder (Inbox,
/// Sent…) gathers the matching folder of every account; an account's own
/// folders appear under its address.
class Folder {
  Folder({
    required this.key,
    required this.name,
    required this.paths,
    this.role,
    this.group,
  });
  final String key;
  final String name;
  final String? role;

  /// Account id → folder path on that account.
  final Map<String, String> paths;

  /// The account address this folder belongs to, in a combined view.
  final String? group;

  String get title =>
      role == null ? name : role![0].toUpperCase() + role!.substring(1);
}

const roleOrder = [
  'inbox',
  'flagged',
  'drafts',
  'sent',
  'archive',
  'all',
  'junk',
  'trash',
];

/// Mail state for the accounts on screen: folders, the open folder's
/// messages (paged, newest first, merged across accounts), search, actions.
class MailController extends ChangeNotifier {
  MailController(this.accounts) : sources = accounts.viewing;
  final Accounts accounts;
  final List<Source> sources;

  bool get combined => sources.length > 1;

  /// Every account's folders, by account id.
  final _boxes = <String, List<Mailbox>>{};
  List<Folder> folders = [];
  String activeKey = '';
  List<MessageSummary> messages = [];
  int total = 0;
  final _pages = <String, int>{};
  final _totals = <String, int>{};
  final _loaded = <String, int>{};
  bool loading = false;
  bool loadingMore = false;
  String? searchQuery;
  String? selectedKey;

  /// Shown to the user as a snackbar; cleared once read.
  String? notice;
  int _listSeq = 0;

  Source? sourceOf(String acct) {
    for (final s in sources) {
      if (s.id == acct) return s;
    }
    return accounts.byId(acct);
  }

  Api apiFor(MessageSummary m) => sourceOf(m.acct)!.api;

  Folder? get activeFolder {
    for (final f in folders) {
      if (f.key == activeKey) return f;
    }
    return null;
  }

  bool get isSentView => const {'sent', 'drafts'}.contains(activeFolder?.role);
  bool get hasMore =>
      searchQuery == null &&
      _totals.entries.any((e) => (_loaded[e.key] ?? 0) < e.value);

  /// The folder with [role] on the account [acct] belongs to.
  String? pathFor(String role, String acct) {
    for (final m in _boxes[acct] ?? const <Mailbox>[]) {
      if (m.role == role) return m.path;
    }
    return null;
  }

  void _notice(Object e) {
    notice = e.toString();
    notifyListeners();
  }

  String? takeNotice() {
    final n = notice;
    notice = null;
    return n;
  }

  Future<void> init() async {
    await Future.wait(
      sources.map((s) async {
        try {
          _boxes[s.id] = await s.api.mailboxes();
        } catch (e) {
          _boxes[s.id] = [];
          _notice('${s.email}: $e');
        }
      }),
    );
    _buildFolders();
    activeKey = folders
        .firstWhere(
          (f) => f.role == 'inbox',
          orElse: () => folders.isEmpty
              ? Folder(key: '', name: 'Inbox', paths: const {})
              : folders.first,
        )
        .key;
    notifyListeners();
    await refresh();
    loadUsage();
  }

  void _buildFolders() {
    final list = <Folder>[];
    if (!combined) {
      final s = sources.isEmpty ? null : sources.first;
      for (final m in _boxes[s?.id] ?? const <Mailbox>[]) {
        list.add(
          Folder(
            key: m.path,
            name: m.name,
            role: m.role,
            paths: {s!.id: m.path},
          ),
        );
      }
    } else {
      for (final role in roleOrder) {
        final paths = <String, String>{};
        for (final s in sources) {
          final p = pathFor(role, s.id);
          if (p != null) paths[s.id] = p;
        }
        if (paths.isNotEmpty) {
          list.add(
            Folder(key: 'role:$role', name: role, role: role, paths: paths),
          );
        }
      }
      for (final s in sources) {
        for (final m in _boxes[s.id] ?? const <Mailbox>[]) {
          if (roleOrder.contains(m.role)) continue;
          list.add(
            Folder(
              key: '${s.id}|${m.path}',
              name: m.name,
              paths: {s.id: m.path},
              group: s.email,
            ),
          );
        }
      }
    }
    folders = list;
  }

  Future<void> open(String key) async {
    if (key == activeKey && searchQuery == null) return;
    activeKey = key;
    searchQuery = null;
    selectedKey = null;
    messages = [];
    notifyListeners();
    await refresh();
  }

  Future<({List<MessageSummary> messages, int total})> _fetch(
    String acct,
    String path,
    int page,
  ) async {
    final api = sourceOf(acct)!.api;
    final r = searchQuery == null
        ? await api.messages(path, page: page)
        : await api.search(path, searchQuery!);
    return (
      messages: [for (final m in r.messages) m.tagged(acct, path)],
      total: r.total,
    );
  }

  static int _newestFirst(MessageSummary a, MessageSummary b) {
    final da = a.date, db = b.date;
    if (da == null || db == null) return b.uid.compareTo(a.uid);
    return db.compareTo(da);
  }

  Future<void> refresh() async {
    final seq = ++_listSeq;
    final folder = activeFolder;
    loading = true;
    notifyListeners();
    try {
      final all = <MessageSummary>[];
      final errors = <String>[];
      _pages.clear();
      _totals.clear();
      _loaded.clear();
      await Future.wait(
        (folder?.paths.entries ?? const <MapEntry<String, String>>[]).map((
          e,
        ) async {
          try {
            final r = await _fetch(e.key, e.value, 0);
            all.addAll(r.messages);
            _pages[e.key] = 0;
            _totals[e.key] = r.total;
            _loaded[e.key] = r.messages.length;
          } catch (err) {
            errors.add(
              combined ? '${sourceOf(e.key)?.email}: $err' : err.toString(),
            );
          }
        }),
      );
      if (seq != _listSeq) return;
      all.sort(_newestFirst);
      messages = all;
      total = _totals.values.fold(0, (a, b) => a + b);
      if (errors.isNotEmpty) _notice(errors.join('\n'));
    } finally {
      if (seq == _listSeq) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMore() async {
    if (!hasMore || loadingMore || loading) return;
    final seq = _listSeq;
    final folder = activeFolder;
    if (folder == null) return;
    loadingMore = true;
    notifyListeners();
    try {
      final more = <MessageSummary>[];
      await Future.wait(
        folder.paths.entries
            .where((e) => (_loaded[e.key] ?? 0) < (_totals[e.key] ?? 0))
            .map((e) async {
              final page = (_pages[e.key] ?? 0) + 1;
              final r = await _fetch(e.key, e.value, page);
              _pages[e.key] = page;
              _totals[e.key] = r.total;
              _loaded[e.key] = (_loaded[e.key] ?? 0) + r.messages.length;
              if (r.messages.isEmpty) _loaded[e.key] = r.total;
              more.addAll(r.messages);
            }),
      );
      if (seq != _listSeq) return;
      final seen = messages.map((m) => m.key).toSet();
      messages = [...messages, ...more.where((m) => !seen.contains(m.key))]
        ..sort(_newestFirst);
    } catch (e) {
      _notice(e);
    } finally {
      loadingMore = false;
      notifyListeners();
    }
  }

  Future<void> search(String q) async {
    final query = q.trim();
    searchQuery = query.isEmpty ? null : query;
    selectedKey = null;
    await refresh();
  }

  void _replace(String key, MessageSummary Function(MessageSummary) f) {
    messages = [for (final m in messages) m.key == key ? f(m) : m];
  }

  /// Opened messages, so going back to one is instant. Message content
  /// never changes on the server, only its flags.
  final _details = <String, MessageDetail>{};

  MessageDetail? cached(MessageSummary m) => _details[m.key];

  /// Load a message's full content and mark it read.
  Future<MessageDetail> load(MessageSummary m) async {
    // Keep the account/folder tags on the detail too (replies need them).
    final detail =
        _details[m.key] ??
        (await apiFor(m).message(m.uid, m.mailbox)).withSummary(m);
    if (_details.length > 60) _details.remove(_details.keys.first);
    _details[m.key] = detail;
    if (!m.seen && !isSentView) {
      _replace(m.key, (x) => x.copyWith(seen: true));
      notifyListeners();
      apiFor(m).flag(m.uid, m.mailbox, r'\Seen', true).catchError((_) {});
    }
    return detail;
  }

  void select(String? key) {
    selectedKey = key;
    notifyListeners();
  }

  bool toggleStar(MessageSummary m) {
    final next = !m.flagged;
    _replace(m.key, (x) => x.copyWith(flagged: next));
    notifyListeners();
    apiFor(
      m,
    ).flag(m.uid, m.mailbox, r'\Flagged', next).catchError((e) => _notice(e));
    return next;
  }

  Future<void> markUnread(MessageSummary m) async {
    _replace(m.key, (x) => x.copyWith(seen: false));
    notifyListeners();
    try {
      await apiFor(m).flag(m.uid, m.mailbox, r'\Seen', false);
    } catch (e) {
      _notice(e);
    }
  }

  /// Whether [m] can be moved to its account's [role] folder from here.
  bool canMove(MessageSummary m, String role) =>
      pathFor(role, m.acct) != null && activeFolder?.role != role;

  /// Move a message out of the folder (archive / trash). Returns false when
  /// there's no such folder on its account.
  Future<bool> moveTo(MessageSummary m, String role, String verb) async {
    final target = pathFor(role, m.acct);
    if (target == null) {
      _notice(
        'No ${role == 'trash' ? 'Trash' : 'Archive'} folder on this account.',
      );
      return false;
    }
    final before = messages;
    messages = messages.where((x) => x.key != m.key).toList();
    total = total > 0 ? total - 1 : 0;
    if (selectedKey == m.key) selectedKey = null;
    notifyListeners();
    try {
      await apiFor(m).move(m.uid, m.mailbox, target);
      _notice('Message $verb.');
      return true;
    } catch (e) {
      messages = before;
      _notice(e);
      return false;
    }
  }

  MessageSummary? byKey(String key) {
    for (final m in messages) {
      if (m.key == key) return m;
    }
    return null;
  }

  // --- storage ---------------------------------------------------------------

  /// Bytes used per account, once measured.
  final used = <String, int>{};

  int? get usedBytes =>
      used.isEmpty ? null : used.values.fold(0, (a, b) => a! + b);
  double get limitGb => sources.fold(0.0, (a, s) => a + s.profile.limitGb);

  Future<void> loadUsage() async {
    await Future.wait(
      sources.map((s) async {
        try {
          used[s.id] = await s.api.usage();
          notifyListeners();
        } catch (_) {
          /* the bar just leaves this account out */
        }
      }),
    );
  }
}
