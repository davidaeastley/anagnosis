import 'package:flutter/material.dart';

import '../data/sources.dart';

/// Material themes for the three viewing modes, matching the exact palette
/// Aletheia's own index.html defines (CSS custom properties --shell-bg,
/// --shell-text, etc.) so both apps feel consistent rather than this one
/// approximating its own version. Aletheia describes them as:
///   Dark (default): light text on a dark page.
///   True Dark: light text on absolute black (#000000) — made for OLED
///     screens, where true-black pixels turn off and save battery.
///   Paperwhite: dark text on warm paper, stronger lines, no animations —
///     made for e-ink screens.
ThemeData themeForViewMode(ViewMode mode) {
  final colors = switch (mode) {
    ViewMode.dark => _ThemeColors.dark,
    ViewMode.trueDark => _ThemeColors.trueDark,
    ViewMode.paper => _ThemeColors.paper,
  };

  final brightness = mode == ViewMode.paper ? Brightness.light : Brightness.dark;

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    scaffoldBackgroundColor: colors.background,
    colorScheme: ColorScheme.fromSeed(
      seedColor: colors.gold,
      brightness: brightness,
      surface: colors.panel,
    ).copyWith(
      primary: colors.gold,
      onSurface: colors.text,
    ),
    appBarTheme: AppBarTheme(backgroundColor: colors.panel, foregroundColor: colors.text),
    cardColor: colors.panel,
    dividerColor: colors.line,
    // Bundled Noto Serif Hebrew/Greek (SIL OFL — see app/fonts/OFL-*.txt) as a
    // fallback, app-wide: the default font (Roboto) has no Hebrew niqqud or
    // Greek polytonic-diacritic glyphs, so without this, Hebrew/Greek text
    // anywhere in the app (vocab cards, grammar examples, reading mode, etc.)
    // falls back to whatever the device happens to ship — correct on some
    // phones, tofu boxes or badly-positioned vowel points on others. Flutter
    // picks the first font in the fallback list that actually has a given
    // character's glyph, so this needs no per-widget wiring: plain Latin text
    // keeps using the theme's default font, Hebrew/Greek characters resolve
    // to these automatically wherever they appear.
    textTheme: ThemeData(brightness: brightness).textTheme.apply(
          bodyColor: colors.text,
          displayColor: colors.text,
          fontFamilyFallback: const ['Noto Serif Hebrew', 'Noto Serif'],
        ),
  );
}

class _ThemeColors {
  final Color background;
  final Color panel;
  final Color line;
  final Color text;
  final Color gold;

  const _ThemeColors({
    required this.background,
    required this.panel,
    required this.line,
    required this.text,
    required this.gold,
  });

  static const dark = _ThemeColors(
    background: Color(0xFF1C1A16),
    panel: Color(0xFF262320),
    line: Color(0xFF3A352C),
    text: Color(0xFFE9E2D3),
    gold: Color(0xFFE8B184),
  );

  static const trueDark = _ThemeColors(
    background: Color(0xFF000000),
    panel: Color(0xFF0A0A0A),
    line: Color(0xFF272522),
    text: Color(0xFFE9E2D3),
    gold: Color(0xFFE8B184),
  );

  static const paper = _ThemeColors(
    background: Color(0xFFF6F3EA),
    panel: Color(0xFFEBE6D8),
    line: Color(0xFF7D7565),
    text: Color(0xFF14120F),
    gold: Color(0xFF7A3F0C),
  );
}

String viewModeLabel(ViewMode mode) => switch (mode) {
      ViewMode.dark => 'Dark Mode',
      ViewMode.trueDark => 'True Dark',
      ViewMode.paper => 'Paperwhite',
    };

String viewModeDescription(ViewMode mode) => switch (mode) {
      ViewMode.dark => 'Light text on a dark page. The default.',
      ViewMode.trueDark =>
        'Light text on an absolutely black page, with no dark gray anywhere. Made for OLED screens, where true black pixels turn off and save battery.',
      ViewMode.paper =>
        'Dark text on a warm paper-white page, with stronger lines and no animations. Made for e-ink screens.',
    };
