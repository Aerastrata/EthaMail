import 'package:flutter/material.dart';

/// EthaMail palette, matching the web client's tokens (web/src/index.css).
class Eth extends ThemeExtension<Eth> {
  final Color canvas,
      shell,
      surface,
      surface2,
      raised,
      border,
      ink,
      inkSoft,
      inkMute;
  const Eth({
    required this.canvas,
    required this.shell,
    required this.surface,
    required this.surface2,
    required this.raised,
    required this.border,
    required this.ink,
    required this.inkSoft,
    required this.inkMute,
  });

  static const aurora300 = Color(0xFF57DCC1);
  static const aurora400 = Color(0xFF22C3A6);
  static const aurora500 = Color(0xFF0EA88F);
  static const aurora600 = Color(0xFF0A8676);
  static const ember = Color(0xFFFF8F3F);

  static const dark = Eth(
    canvas: Color(0xFF0C1217),
    shell: Color(0xFF04070A),
    surface: Color(0xFF0F161C),
    surface2: Color(0xFF131B22),
    raised: Color(0xFF182129),
    border: Color(0xFF202B34),
    ink: Color(0xFFE8F0F0),
    inkSoft: Color(0xFF9EB0B2),
    inkMute: Color(0xFF6C7E80),
  );

  static const light = Eth(
    canvas: Color(0xFFF4F7F6),
    shell: Color(0xFFE2E8E7),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFF8FAFA),
    raised: Color(0xFFFFFFFF),
    border: Color(0xFFE0E6E5),
    ink: Color(0xFF121C1E),
    inkSoft: Color(0xFF4E5C5C),
    inkMute: Color(0xFF849291),
  );

  static Eth of(BuildContext c) => Theme.of(c).extension<Eth>()!;

  @override
  Eth copyWith() => this;

  @override
  Eth lerp(Eth? other, double t) => t < 0.5 ? this : (other ?? this);
}

/// A colour theme: page colours plus an accent.
class EthTheme {
  const EthTheme({
    required this.id,
    required this.name,
    required this.brightness,
    required this.palette,
    required this.accent,
    required this.onAccent,
    required this.pair,
  });
  final String id;
  final String name;
  final Brightness brightness;
  final Eth palette;
  final Color accent;
  final Color onAccent;

  /// The matching theme for the other brightness (used with "Sync with
  /// system").
  final String pair;

  bool get dark => brightness == Brightness.dark;
}

Eth _dark(
  int canvas,
  int shell,
  int surface,
  int surface2,
  int raised,
  int border,
  int ink,
  int inkSoft,
  int inkMute,
) => Eth(
  canvas: Color(canvas),
  shell: Color(shell),
  surface: Color(surface),
  surface2: Color(surface2),
  raised: Color(raised),
  border: Color(border),
  ink: Color(ink),
  inkSoft: Color(inkSoft),
  inkMute: Color(inkMute),
);

final themes = <EthTheme>[
  const EthTheme(
    id: 'kelp',
    name: 'Kelp',
    brightness: Brightness.dark,
    palette: Eth.dark,
    accent: Eth.aurora400,
    onAccent: Color(0xFF04201B),
    pair: 'kelp-light',
  ),
  EthTheme(
    id: 'carbon',
    name: 'Carbon',
    brightness: Brightness.dark,
    palette: _dark(
      0xFF1B1B1F,
      0xFF121215,
      0xFF222227,
      0xFF28282E,
      0xFF2E2E35,
      0xFF35353D,
      0xFFECECF1,
      0xFFA9A9B5,
      0xFF75757F,
    ),
    accent: const Color(0xFF9D8CFF),
    onAccent: const Color(0xFF1A1433),
    pair: 'paper',
  ),
  EthTheme(
    id: 'midnight',
    name: 'Midnight',
    brightness: Brightness.dark,
    palette: _dark(
      0xFF000000,
      0xFF000000,
      0xFF0A0A0B,
      0xFF111113,
      0xFF161618,
      0xFF1F1F22,
      0xFFEDEDED,
      0xFFA3A3A3,
      0xFF6E6E6E,
    ),
    accent: const Color(0xFF6EC8FF),
    onAccent: const Color(0xFF00243A),
    pair: 'sky',
  ),
  EthTheme(
    id: 'ocean',
    name: 'Ocean',
    brightness: Brightness.dark,
    palette: _dark(
      0xFF0D1526,
      0xFF070C17,
      0xFF111C30,
      0xFF16233A,
      0xFF1B2A44,
      0xFF22324F,
      0xFFE6EDF9,
      0xFF9DB0CF,
      0xFF6A7D9C,
    ),
    accent: const Color(0xFF5B9BFF),
    onAccent: const Color(0xFF041A3D),
    pair: 'sky',
  ),
  EthTheme(
    id: 'ember',
    name: 'Ember',
    brightness: Brightness.dark,
    palette: _dark(
      0xFF17120F,
      0xFF0E0A08,
      0xFF1D1714,
      0xFF241D19,
      0xFF2B231E,
      0xFF372D26,
      0xFFF3EAE4,
      0xFFBCA99C,
      0xFF877569,
    ),
    accent: Eth.ember,
    onAccent: const Color(0xFF2B1300),
    pair: 'sand',
  ),
  EthTheme(
    id: 'plum',
    name: 'Plum',
    brightness: Brightness.dark,
    palette: _dark(
      0xFF1A1320,
      0xFF110C15,
      0xFF211829,
      0xFF281E31,
      0xFF2F2439,
      0xFF3A2D46,
      0xFFF1E9F6,
      0xFFB7A6C4,
      0xFF84738F,
    ),
    accent: const Color(0xFFF06292),
    onAccent: const Color(0xFF3A0A1D),
    pair: 'paper',
  ),
  const EthTheme(
    id: 'kelp-light',
    name: 'Kelp light',
    brightness: Brightness.light,
    palette: Eth.light,
    accent: Eth.aurora600,
    onAccent: Colors.white,
    pair: 'kelp',
  ),
  EthTheme(
    id: 'paper',
    name: 'Paper',
    brightness: Brightness.light,
    palette: _dark(
      0xFFF7F6F3,
      0xFFE9E7E2,
      0xFFFFFFFF,
      0xFFFAF9F7,
      0xFFFFFFFF,
      0xFFE5E2DC,
      0xFF1C1B1F,
      0xFF55535C,
      0xFF8B8892,
    ),
    accent: const Color(0xFF5B4BDB),
    onAccent: Colors.white,
    pair: 'carbon',
  ),
  EthTheme(
    id: 'sky',
    name: 'Sky',
    brightness: Brightness.light,
    palette: _dark(
      0xFFF1F6FC,
      0xFFDCE7F5,
      0xFFFFFFFF,
      0xFFF6F9FD,
      0xFFFFFFFF,
      0xFFDDE6F1,
      0xFF0F1B2D,
      0xFF4A5A70,
      0xFF8090A6,
    ),
    accent: const Color(0xFF1E6FE0),
    onAccent: Colors.white,
    pair: 'ocean',
  ),
  EthTheme(
    id: 'sand',
    name: 'Sand',
    brightness: Brightness.light,
    palette: _dark(
      0xFFF8F3EC,
      0xFFEDE3D6,
      0xFFFFFCF8,
      0xFFFBF7F1,
      0xFFFFFFFF,
      0xFFE8DDCF,
      0xFF241C14,
      0xFF64554A,
      0xFF97887B,
    ),
    accent: const Color(0xFFB8631C),
    onAccent: Colors.white,
    pair: 'ember',
  ),
];

EthTheme themeById(String id) =>
    themes.firstWhere((t) => t.id == id, orElse: () => themes.first);

/// The logo's colours: the theme's accent, or the original teal.
class EthLogo extends ThemeExtension<EthLogo> {
  const EthLogo(this.start, this.end, this.word);
  final Color start, end;

  /// Colour of "Mail" in the wordmark.
  final Color word;

  static const original = EthLogo(Eth.aurora400, Eth.aurora600, Eth.aurora400);

  static EthLogo of(BuildContext c) =>
      Theme.of(c).extension<EthLogo>() ?? original;

  @override
  EthLogo copyWith() => this;

  @override
  EthLogo lerp(EthLogo? other, double t) => t < 0.5 ? this : (other ?? this);
}

ThemeData buildTheme(EthTheme t, {bool originalLogo = false}) {
  final logo = originalLogo || t.id == 'kelp' || t.id == 'kelp-light'
      ? EthLogo.original
      : EthLogo(t.accent, Color.lerp(t.accent, Colors.black, 0.3)!, t.accent);
  final b = t.brightness;
  final e = t.palette;
  final accent = t.accent;
  final scheme = ColorScheme.fromSeed(
    seedColor: accent,
    brightness: b,
    primary: accent,
    onPrimary: t.onAccent,
    surface: e.surface,
    onSurface: e.ink,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: b,
    colorScheme: scheme,
    scaffoldBackgroundColor: e.canvas,
    dividerColor: e.border,
    extensions: [e, logo],
    appBarTheme: AppBarTheme(
      backgroundColor: e.canvas,
      foregroundColor: e.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    drawerTheme: DrawerThemeData(backgroundColor: e.surface),
    dividerTheme: DividerThemeData(color: e.border, space: 1, thickness: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: e.surface2,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: e.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: e.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: accent, width: 1.5),
      ),
      isDense: true,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: e.raised,
      contentTextStyle: TextStyle(color: e.ink),
    ),
  );
}
