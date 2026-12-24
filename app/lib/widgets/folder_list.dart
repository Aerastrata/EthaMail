import 'package:flutter/material.dart';

import '../format.dart';
import '../mail_controller.dart';
import '../theme.dart';
import 'logo.dart';
import 'window_bar.dart';

IconData folderIcon(String? role) => switch (role) {
  'inbox' => Icons.inbox_outlined,
  'sent' => Icons.send_outlined,
  'drafts' => Icons.edit_note_outlined,
  'trash' => Icons.delete_outline,
  'junk' => Icons.report_gmailerrorred_outlined,
  'archive' => Icons.archive_outlined,
  'all' => Icons.all_inbox_outlined,
  'flagged' => Icons.star_outline,
  _ => Icons.folder_outlined,
};

List<Folder> _sorted(Iterable<Folder> list) {
  int rank(Folder f) {
    final i = roleOrder.indexOf(f.role ?? '');
    return i < 0 ? roleOrder.length : i;
  }

  return [...list]..sort((a, b) {
    final r = rank(a).compareTo(rank(b));
    return r != 0 ? r : a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
}

/// Brand header, Compose button, folders and the storage bar. Collapsed
/// ([rail]), just icons down the side.
class FolderList extends StatelessWidget {
  const FolderList({
    super.key,
    required this.mail,
    required this.onCompose,
    required this.onSelected,
    this.rail = false,
    this.header,
    this.onSettings,
  });

  /// Phones (Proton-style drawer): your account at the top instead of the
  /// logo and Compose button, and Settings at the bottom.
  final Widget? header;
  final VoidCallback? onSettings;
  final MailController mail;
  final VoidCallback onCompose;
  final VoidCallback onSelected;
  final bool rail;

  @override
  Widget build(BuildContext context) {
    final e = Eth.of(context);
    final all = _sorted(mail.folders);
    final main = all.where((f) => f.role != null).toList();
    final custom = all.where((f) => f.role == null).toList();
    void open(Folder f) {
      mail.open(f.key);
      onSelected();
    }

    if (rail) {
      return SafeArea(
        right: false,
        child: Column(
          children: [
            const WindowDragArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 18, 16, 14),
                child: EthMark(size: 28),
              ),
            ),
            Tooltip(
              message: 'Compose',
              child: FilledButton(
                onPressed: onCompose,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(46, 46),
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Icon(Icons.edit_outlined, size: 20),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                children: [
                  for (final f in [...main, ...custom])
                    _RailItem(
                      folder: f,
                      selected: f.key == mail.activeKey,
                      onTap: () => open(f),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    Widget group(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 6),
      child: Text(
        title,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
          color: e.inkMute,
        ),
      ),
    );
    final groups = <String?, List<Folder>>{};
    for (final f in custom) {
      groups.putIfAbsent(f.group, () => []).add(f);
    }

    return SafeArea(
      right: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null) ...[
            header!,
            Divider(height: 1, color: e.border),
            const SizedBox(height: 8),
          ] else ...[
            const WindowDragArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 18, 20, 14),
                child: Row(children: [EthWordmark()]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: FilledButton.icon(
                onPressed: onCompose,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Compose'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                for (final f in main)
                  _FolderTile(
                    folder: f,
                    selected: f.key == mail.activeKey,
                    onTap: () => open(f),
                  ),
                for (final g in groups.entries) ...[
                  group((g.key ?? 'Folders').toUpperCase()),
                  for (final f in g.value)
                    _FolderTile(
                      folder: f,
                      selected: f.key == mail.activeKey,
                      onTap: () => open(f),
                    ),
                ],
              ],
            ),
          ),
          if (onSettings != null) ...[
            Divider(height: 1, color: e.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
              child: ListTile(
                dense: true,
                iconColor: e.inkSoft,
                textColor: e.ink,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: const Icon(Icons.settings_outlined, size: 20),
                title: const Text(
                  'Settings',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                ),
                onTap: onSettings,
              ),
            ),
          ],
          if (mail.usedBytes != null)
            _UsageBar(used: mail.usedBytes!, limitGb: mail.limitGb),
        ],
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.folder,
    required this.selected,
    required this.onTap,
  });
  final Folder folder;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final e = Eth.of(context);
    final accent = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Tooltip(
        message: folder.group == null
            ? folder.title
            : '${folder.title} (${folder.group})',
        child: Material(
          color: selected ? accent.withValues(alpha: 0.14) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: SizedBox(
              height: 42,
              child: Icon(
                folderIcon(folder.role),
                size: 21,
                color: selected ? accent : e.inkSoft,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Storage used against the plan size, at the foot of the folder list.
class _UsageBar extends StatelessWidget {
  const _UsageBar({required this.used, required this.limitGb});
  final int used;
  final double limitGb;

  @override
  Widget build(BuildContext context) {
    final e = Eth.of(context);
    final limit = limitGb * 1024 * 1024 * 1024;
    final share = limit <= 0 ? 0.0 : (used / limit).clamp(0.0, 1.0);
    final color = share >= 0.9
        ? const Color(0xFFE5534B)
        : share >= 0.75
        ? Eth.ember
        : Theme.of(context).colorScheme.primary;
    final usedText = used <= 0 ? '0 MB' : formatSize(used);
    final limitText = limitGb == limitGb.roundToDouble()
        ? '${limitGb.toInt()} GB'
        : '$limitGb GB';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Tooltip(
        message: '${(share * 100).toStringAsFixed(1)}% of your storage used',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: share < 0.01 && used > 0 ? 0.01 : share,
                minHeight: 5,
                color: color,
                backgroundColor: e.border,
              ),
            ),
            const SizedBox(height: 7),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: usedText,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: e.inkSoft,
                    ),
                  ),
                  TextSpan(text: ' / $limitText'),
                ],
              ),
              style: TextStyle(fontSize: 12, color: e.inkMute),
            ),
          ],
        ),
      ),
    );
  }
}

class _FolderTile extends StatelessWidget {
  const _FolderTile({
    required this.folder,
    required this.selected,
    required this.onTap,
  });
  final Folder folder;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final e = Eth.of(context);
    final accent = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: ListTile(
        dense: true,
        selected: selected,
        selectedTileColor: accent.withValues(alpha: 0.12),
        selectedColor: accent,
        iconColor: e.inkSoft,
        textColor: e.ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        leading: Icon(folderIcon(folder.role), size: 20),
        title: Text(
          folder.title,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
        onTap: onTap,
      ),
    );
  }
}
