import 'package:flutter/material.dart';

/// General Academic colours (29 Dec 2026): four themes, six accents.
@immutable
class PC extends ThemeExtension<PC> {
  final Color bg, surface2, paper, line, line2, ink, ink2, muted, sl;
  final Color accent, accentSoft, onPrimary, ok, okSoft, warn, bad;
  final Color mica2, mica3, mica4;
  final bool dark;
  final String name;

  const PC({
    required this.bg,
    required this.surface2,
    required this.paper,
    required this.line,
    required this.line2,
    required this.ink,
    required this.ink2,
    required this.muted,
    required this.sl,
    required this.accent,
    required this.accentSoft,
    required this.onPrimary,
    required this.ok,
    required this.okSoft,
    required this.warn,
    required this.bad,
    required this.mica2,
    required this.mica3,
    required this.mica4,
    required this.dark,
    required this.name,
  });

  static const midnight = PC(
    bg: Color(0xFF111110),
    surface2: Color(0xFF1D1C1A),
    paper: Color(0xFF191917),
    line: Color(0xFF2A2926),
    line2: Color(0xFF3B3934),
    ink: Color(0xFFF1EEE8),
    ink2: Color(0xFFD5D1C8),
    muted: Color(0xFFA19C92),
    sl: Color(0xFFBDB7AC),
    accent: Color(0xFFF0894A),
    accentSoft: Color(0xFF33221A),
    onPrimary: Color(0xFF111110),
    ok: Color(0xFF6FCB91),
    okSoft: Color(0xFF17291E),
    warn: Color(0xFFE7B24E),
    bad: Color(0xFFF28A7E),
    mica2: Color(0xFFE2457A),
    mica3: Color(0xFF3F6FF0),
    mica4: Color(0xFF1FA996),
    dark: true,
    name: 'midnight',
  );

  static const light = PC(
    bg: Color(0xFFFAF9F7),
    surface2: Color(0xFFF0EEE9),
    paper: Color(0xFFFFFFFF),
    line: Color(0xFFE7E4DD),
    line2: Color(0xFFD4D0C7),
    ink: Color(0xFF141414),
    ink2: Color(0xFF34322E),
    muted: Color(0xFF6A665E),
    sl: Color(0xFF57534C),
    accent: Color(0xFFC4410C),
    accentSoft: Color(0xFFFAEADF),
    onPrimary: Color(0xFFFAF9F7),
    ok: Color(0xFF2E7A4B),
    okSoft: Color(0xFFE6F1E9),
    warn: Color(0xFF9A5B0A),
    bad: Color(0xFFB3261E),
    mica2: Color(0xFFFF7EB3),
    mica3: Color(0xFF6EA8FF),
    mica4: Color(0xFF4FD1A5),
    dark: false,
    name: 'light',
  );

  static const ivory = PC(
    bg: Color(0xFFF3EDE1),
    surface2: Color(0xFFE9E1D1),
    paper: Color(0xFFFCF9F2),
    line: Color(0xFFE1D8C6),
    line2: Color(0xFFCDC2AD),
    ink: Color(0xFF1E1A15),
    ink2: Color(0xFF3A342B),
    muted: Color(0xFF655C4E),
    sl: Color(0xFF5A5245),
    accent: Color(0xFFB4471B),
    accentSoft: Color(0xFFF1DFCF),
    onPrimary: Color(0xFFF3EDE1),
    ok: Color(0xFF2F6E3F),
    okSoft: Color(0xFFE3EBDA),
    warn: Color(0xFF93530A),
    bad: Color(0xFFA6301F),
    mica2: Color(0xFFF28C9A),
    mica3: Color(0xFFE9B949),
    mica4: Color(0xFF7FB6DC),
    dark: false,
    name: 'ivory',
  );

  static const plum = PC(
    bg: Color(0xFF1A1120),
    surface2: Color(0xFF2A1D33),
    paper: Color(0xFF221729),
    line: Color(0xFF37283F),
    line2: Color(0xFF4D3959),
    ink: Color(0xFFF3ECF4),
    ink2: Color(0xFFDACDDC),
    muted: Color(0xFFAC98B1),
    sl: Color(0xFFC6B6CA),
    accent: Color(0xFFF4A27A),
    accentSoft: Color(0xFF3A2523),
    onPrimary: Color(0xFF1A1120),
    ok: Color(0xFF74CFA0),
    okSoft: Color(0xFF1A2C25),
    warn: Color(0xFFE9B656),
    bad: Color(0xFFF58C8C),
    mica2: Color(0xFFE04D93),
    mica3: Color(0xFF7A5CF0),
    mica4: Color(0xFF23A994),
    dark: true,
    name: 'plum',
  );

  static const all = [light, ivory, midnight, plum];
  static const labels = {'light': 'Light', 'ivory': 'Ivory', 'midnight': 'Midnight', 'plum': 'Plum'};

  static PC byName(String n, {String accent = 'clay'}) =>
      all.firstWhere((t) => t.name == n, orElse: () => midnight).withAccent(accent);

  /// The accent picker: (light, ivory, midnight, plum) per accent.
  static const accents = <String, List<int>>{
    'clay': [0xFFC4410C, 0xFFB4471B, 0xFFF0894A, 0xFFF4A27A],
    'crimson': [0xFFB4233C, 0xFFA3263A, 0xFFFF8FA3, 0xFFFF8FB0],
    'blue': [0xFF2456C7, 0xFF245BB8, 0xFF7FA8FF, 0xFF8DB0FF],
    'violet': [0xFF6B3FC2, 0xFF663DB0, 0xFFB9A0FF, 0xFFD7A6FF],
    'teal': [0xFF0E7480, 0xFF0B6B75, 0xFF4CC9C0, 0xFF5FD0C0],
    'amber': [0xFF8A5A00, 0xFF7E5300, 0xFFE8C25A, 0xFFEBC866],
  };
  static const accentLabels = {
    'clay': ('Kil', 'Köz'),
    'crimson': ('Kızıl', 'Gül'),
    'blue': ('Mavi', 'Gök'),
    'violet': ('Mor', 'Leylak'),
    'teal': ('Turkuaz', 'Nane'),
    'amber': ('Kehribar', 'Altın'),
  };

  Color accentFor(String key) {
    final v = accents[key] ?? accents['clay']!;
    return Color(v[const ['light', 'ivory', 'midnight', 'plum'].indexOf(name).clamp(0, 3)]);
  }

  PC withAccent(String key) {
    if (key == 'clay' || !accents.containsKey(key)) return this;
    final a = accentFor(key);
    return PC(
      bg: bg, surface2: surface2, paper: paper, line: line, line2: line2, ink: ink, ink2: ink2, muted: muted, sl: sl,
      accent: a,
      accentSoft: Color.lerp(paper, a, dark ? 0.18 : 0.12)!,
      onPrimary: onPrimary, ok: ok, okSoft: okSoft, warn: warn, bad: bad,
      mica2: mica2, mica3: mica3, mica4: mica4, dark: dark, name: name,
    );
  }

  /// Kickers: the accent mixed 72% into ink.
  Color get kicker => Color.lerp(ink, accent, 0.72)!;

  static PC of(BuildContext context) => Theme.of(context).extension<PC>()!;

  @override
  PC copyWith() => this;

  @override
  PC lerp(ThemeExtension<PC>? other, double t) => (other is PC && t >= 0.5) ? other : this;
}

/// Type: Inter everywhere, six sizes (12, 14, 16, 20, 28, 34), JetBrains Mono for counts.
class T {
  static const sizes = [12.0, 14.0, 16.0, 20.0, 28.0, 34.0];

  /// Snaps any requested size to the six sizes of the system.
  static double snap(double s) {
    var best = sizes.first;
    for (final x in sizes) {
      if ((x - s).abs() < (best - s).abs()) best = x;
    }
    return best;
  }

  static TextStyle display(BuildContext c, {double size = 28, Color? color, FontWeight weight = FontWeight.w500}) {
    final s = snap(size);
    return TextStyle(
      fontFamily: 'Inter',
      fontSize: s,
      fontWeight: s >= 34 ? FontWeight.w600 : weight,
      letterSpacing: s >= 20 ? -0.02 * s : -0.01 * s,
      height: s >= 28 ? 1.12 : 1.2,
      color: color ?? PC.of(c).ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static TextStyle body(BuildContext c,
          {double size = 14, Color? color, FontWeight weight = FontWeight.w400, double height = 1.45}) =>
      TextStyle(
          fontFamily: 'Inter',
          fontSize: snap(size),
          fontWeight: weight,
          letterSpacing: 0,
          height: height,
          color: color ?? PC.of(c).ink);

  static TextStyle mono(BuildContext c, {double size = 12, Color? color, FontWeight weight = FontWeight.w500}) =>
      TextStyle(
        fontFamily: 'JetBrainsMono',
        letterSpacing: 0,
        fontSize: snap(size),
        fontWeight: weight,
        color: color ?? PC.of(c).muted,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  /// The small line above a title: sentence case, 14/600, accent mixed into ink.
  static TextStyle kicker(BuildContext c) =>
      TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600, height: 1.45, color: PC.of(c).kicker);
}

ThemeData buildTheme(PC c) {
  final base = c.dark ? ThemeData.dark(useMaterial3: true) : ThemeData.light(useMaterial3: true);
  return base.copyWith(
    colorScheme: ColorScheme(
      brightness: c.dark ? Brightness.dark : Brightness.light,
      primary: c.ink,
      onPrimary: c.onPrimary,
      secondary: c.accent,
      onSecondary: c.onPrimary,
      error: c.bad,
      onError: c.onPrimary,
      surface: c.bg,
      onSurface: c.ink,
    ),
    scaffoldBackgroundColor: c.bg,
    canvasColor: c.bg,
    dividerColor: c.line,
    textTheme: base.textTheme.apply(fontFamily: 'Inter', bodyColor: c.ink, displayColor: c.ink),
    extensions: [c],
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.bg,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    ),
    dialogTheme: DialogThemeData(backgroundColor: c.paper, surfaceTintColor: Colors.transparent),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.ink,
      contentTextStyle: TextStyle(fontFamily: 'Inter', color: c.bg),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStatePropertyAll(c.bg),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? c.ink : c.line2),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.accent),
  );
}

InputDecoration fieldDeco(BuildContext context, {String? label, String? hint}) {
  final c = PC.of(context);
  OutlineInputBorder b(Color col, [double w = 1]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: col, width: w));
  return InputDecoration(
    labelText: label,
    hintText: hint,
    filled: true,
    fillColor: c.paper,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    labelStyle: TextStyle(fontFamily: 'Inter', color: c.muted),
    hintStyle: TextStyle(fontFamily: 'Inter', color: c.muted),
    border: b(c.line2),
    enabledBorder: b(c.line2),
    focusedBorder: b(c.ink, 1.4),
  );
}
