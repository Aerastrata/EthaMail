import 'package:flutter/material.dart';

import '../settings.dart';
import '../theme.dart';
import '../widgets/click_shield.dart';

/// Settings: a centred window on wide screens, a bottom sheet on phones.
/// Account things (name, picture, servers) live in Manage account.
Future<void> showSettingsSheet(
  BuildContext context, {
  required AppSettings settings,
}) {
  final wide = MediaQuery.sizeOf(context).width >= 760;
  Widget panel(BuildContext c) => ListenableBuilder(
    listenable: settings,
    builder: (c, _) => _SettingsPanel(settings: settings, wide: wide),
  );
  if (wide) {
    return showDialog(
      context: context,
      builder: (c) => ClickShield(
        child: Dialog(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560, maxHeight: 760),
            child: panel(c),
          ),
        ),
      ),
    );
  }
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(c).height * 0.85,
        ),
        child: panel(c),
      ),
    ),
  );
}

class _SettingsPanel extends StatelessWidget {
  const _SettingsPanel({required this.settings, required this.wide});
  final AppSettings settings;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final e = Eth.of(context);

    Widget heading(String title, [String? sub]) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: e.ink,
            ),
          ),
          if (sub != null) ...[
            const SizedBox(height: 2),
            Text(sub, style: TextStyle(fontSize: 12.5, color: e.inkMute)),
          ],
        ],
      ),
    );

    Widget choice<T>(
      String title,
      T value,
      Map<T, String> options,
      ValueChanged<T> onChanged,
    ) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: TextStyle(fontSize: 14, color: e.ink)),
          ),
          SegmentedButton<T>(
            showSelectedIcon: false,
            segments: [
              for (final o in options.entries)
                ButtonSegment(value: o.key, label: Text(o.value)),
            ],
            selected: {value},
            onSelectionChanged: (s) => onChanged(s.first),
          ),
        ],
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (wide)
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 10, 14),
            child: Row(
              children: [
                Text(
                  'Settings',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: e.ink,
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Close settings',
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
        if (wide) Divider(height: 1, color: e.border),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
            children: [
              Row(
                children: [
                  Expanded(child: heading('Theme: ${settings.theme.name}')),
                  Text(
                    'Sync with system',
                    style: TextStyle(fontSize: 13, color: e.inkSoft),
                  ),
                  const SizedBox(width: 8),
                  Tooltip(
                    message:
                        "Follow your device's light or dark mode, using "
                        "this theme's light or dark version.",
                    child: Switch(
                      value: settings.syncSystem,
                      onChanged: settings.setSyncSystem,
                    ),
                  ),
                ],
              ),
              GridView.count(
                crossAxisCount: wide ? 4 : 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.25,
                children: [
                  for (final t in themes)
                    _ThemeTile(
                      theme: t,
                      selected: t.id == settings.themeId,
                      onTap: () => settings.setTheme(t.id),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: heading(
                      'Keep the original logo',
                      'Off: the EthaMail logo takes on each theme\'s colour.',
                    ),
                  ),
                  const SizedBox(width: 16),
                  Switch(
                    value: settings.originalLogo,
                    onChanged: settings.setOriginalLogo,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              heading('Reading pane', 'Where an opened message shows.'),
              for (final p in ReadingPane.values)
                _PaneOption(
                  pane: p,
                  selected: settings.readingPane == p,
                  onTap: () => settings.setReadingPane(p),
                ),
              const SizedBox(height: 18),
              heading('Layout'),
              choice<Density>('Density', settings.density, const {
                Density.comfortable: 'Comfortable',
                Density.compact: 'Compact',
              }, settings.setDensity),
              choice<ComposerSize>('Composer', settings.composer, const {
                ComposerSize.normal: 'Normal',
                ComposerSize.maximized: 'Maximized',
              }, settings.setComposer),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: heading(
                      'Blend emails into theme',
                      'Strip light backgrounds so HTML mail matches the app. '
                          'Turn off to see each email\'s original design.',
                    ),
                  ),
                  const SizedBox(width: 16),
                  Switch(
                    value: settings.blendEmails,
                    onChanged: settings.setBlendEmails,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Your name, picture, storage limit and mail servers are under '
                'your picture → Manage account.',
                style: TextStyle(fontSize: 12, color: e.inkMute),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A theme preview: sidebar, accent and page colours.
class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    required this.theme,
    required this.selected,
    required this.onTap,
  });
  final EthTheme theme;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final e = Eth.of(context);
    final p = theme.palette;
    final ring = Theme.of(context).colorScheme.primary;
    Widget bar(double w, Color c) => Container(
      width: w,
      height: 4,
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: c,
        borderRadius: BorderRadius.circular(2),
      ),
    );
    return Tooltip(
      message: theme.name,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? ring : e.border,
              width: selected ? 2.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: 2,
                        child: Container(
                          color: p.surface,
                          padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              bar(20, theme.accent),
                              bar(14, p.inkMute.withValues(alpha: 0.6)),
                              bar(17, p.inkMute.withValues(alpha: 0.6)),
                              bar(12, p.inkMute.withValues(alpha: 0.6)),
                            ],
                          ),
                        ),
                      ),
                      Expanded(flex: 4, child: Container(color: p.canvas)),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 1),
                child: Text(
                  theme.name,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: selected ? e.ink : e.inkSoft,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One reading-pane choice with a small picture of it, like Gmail's.
class _PaneOption extends StatelessWidget {
  const _PaneOption({
    required this.pane,
    required this.selected,
    required this.onTap,
  });
  final ReadingPane pane;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final e = Eth.of(context);
    final accent = Theme.of(context).colorScheme.primary;
    final title = switch (pane) {
      ReadingPane.none => 'No split',
      ReadingPane.right => 'Right of inbox',
      ReadingPane.below => 'Below inbox',
    };
    Widget lines(int n) => Column(
      children: [
        for (var i = 0; i < n; i++)
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: e.border)),
              ),
            ),
          ),
      ],
    );
    Widget message() => Padding(
      padding: const EdgeInsets.all(5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final c in [accent, e.inkMute, e.inkMute])
            Container(
              width: 26,
              height: 3,
              margin: const EdgeInsets.only(bottom: 3),
              color: c.withValues(alpha: 0.7),
            ),
        ],
      ),
    );
    final preview = Container(
      width: 84,
      height: 50,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: e.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: e.border),
      ),
      child: switch (pane) {
        ReadingPane.none => lines(4),
        ReadingPane.right => Row(
          children: [
            Expanded(child: lines(4)),
            VerticalDivider(width: 1, color: e.border),
            Expanded(child: message()),
          ],
        ),
        ReadingPane.below => Column(
          children: [
            Expanded(child: lines(2)),
            Expanded(child: message()),
          ],
        ),
      },
    );
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? accent : e.inkMute,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(title, style: TextStyle(fontSize: 14, color: e.ink)),
            ),
            preview,
          ],
        ),
      ),
    );
  }
}
