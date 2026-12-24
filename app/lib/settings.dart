import 'package:flutter/material.dart';

import 'storage.dart';
import 'theme.dart';

/// Where an opened message shows.
enum ReadingPane {
  /// The message takes over the window.
  none,

  /// Beside the list (Outlook-style).
  right,

  /// Under the list.
  below,
}

enum Density { comfortable, compact }

enum ComposerSize { normal, maximized }

/// App preferences, persisted on the device.
class AppSettings extends ChangeNotifier {
  AppSettings(this._store) {
    // Earlier versions stored light/dark/system and split/full.
    final oldTheme = _store.get('ethamail.theme');
    themeId =
        _store.get(_themeIdKey) ??
        (oldTheme == 'light' ? 'kelp-light' : 'kelp');
    final sync = _store.get(_syncKey);
    syncSystem = sync == null ? oldTheme == null : sync == 'on';
    final pane = _store.get(_paneKey);
    readingPane = ReadingPane.values.firstWhere(
      (p) => p.name == pane,
      orElse: () => _store.get('ethamail.layout') == 'full'
          ? ReadingPane.none
          : ReadingPane.right,
    );
    density = _store.get(_densityKey) == 'compact'
        ? Density.compact
        : Density.comfortable;
    composer = _store.get(_composerKey) == 'maximized'
        ? ComposerSize.maximized
        : ComposerSize.normal;
    blendEmails = _store.get(_blendKey) != 'off';
    originalLogo = _store.get(_logoKey) == 'original';
  }
  static const _logoKey = 'ethamail.logo';

  /// Keep the teal EthaMail logo whatever the theme (off: the logo takes the
  /// theme's accent colour).
  late bool originalLogo;

  void setOriginalLogo(bool v) {
    originalLogo = v;
    _set(_logoKey, v ? 'original' : null);
  }

  final Store _store;
  static const _themeIdKey = 'ethamail.themeId';
  static const _syncKey = 'ethamail.themeSync';
  static const _paneKey = 'ethamail.readingPane';
  static const _densityKey = 'ethamail.density';
  static const _composerKey = 'ethamail.composer';
  static const _blendKey = 'ethamail.blend';

  late String themeId;

  /// Follow the system's light/dark setting, using the chosen theme's
  /// light or dark counterpart.
  late bool syncSystem;
  late ReadingPane readingPane;
  late Density density;
  late ComposerSize composer;

  /// Show HTML emails on the app's own background (light backgrounds removed,
  /// dark text lightened) instead of their original white page.
  late bool blendEmails;

  EthTheme get theme => themeById(themeId);

  ThemeMode get themeMode => syncSystem
      ? ThemeMode.system
      : theme.dark
      ? ThemeMode.dark
      : ThemeMode.light;

  /// The theme to use when the app is in [b] mode.
  EthTheme themeFor(Brightness b) {
    final t = theme;
    return t.brightness == b ? t : themeById(t.pair);
  }

  void _set(String key, String? value) {
    _store.set(key, value);
    notifyListeners();
  }

  void setTheme(String id) {
    themeId = id;
    _set(_themeIdKey, id);
  }

  void setSyncSystem(bool v) {
    syncSystem = v;
    _set(_syncKey, v ? 'on' : 'off');
  }

  void setReadingPane(ReadingPane p) {
    readingPane = p;
    _set(_paneKey, p.name);
  }

  void setDensity(Density d) {
    density = d;
    _set(_densityKey, d.name);
  }

  void setComposer(ComposerSize c) {
    composer = c;
    _set(_composerKey, c.name);
  }

  void setBlendEmails(bool v) {
    blendEmails = v;
    _set(_blendKey, v ? null : 'off');
  }
}
