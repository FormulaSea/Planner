import 'package:flutter/material.dart';

/// General Academic colours (Midnight and Light themes, Clay accent).
@immutable
class PC extends ThemeExtension<PC> {
  final Color bg, surface2, paper, line, line2, ink, ink2, muted, sl;
  final Color accent, accentSoft, onPrimary, ok, okSoft, warn, bad;
  final bool dark;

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
    required this.dark,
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
    dark: true,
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
    dark: false,
  );

  static PC of(BuildContext context) => Theme.of(context).extension<PC>()!;

  @override
  PC copyWith() => this;

  @override
  PC lerp(ThemeExtension<PC>? other, double t) => (other is PC && t >= 0.5) ? other : this;
}

class T {
  static TextStyle display(BuildContext c, {double size = 30, Color? color, FontWeight weight = FontWeight.w500}) =>
      TextStyle(
        fontFamily: 'InterTight',
        fontSize: size,
        fontWeight: weight,
        letterSpacing: -0.022 * size,
        height: 1.12,
        color: color ?? PC.of(c).ink,
      );

  static TextStyle body(BuildContext c,
          {double size = 14.5, Color? color, FontWeight weight = FontWeight.w400, double height = 1.4}) =>
      TextStyle(fontFamily: 'Inter', fontSize: size, fontWeight: weight, height: height, color: color ?? PC.of(c).ink);

  static TextStyle mono(BuildContext c, {double size = 11.5, Color? color, FontWeight weight = FontWeight.w500}) =>
      TextStyle(fontFamily: 'JetBrainsMono', fontSize: size, fontWeight: weight, color: color ?? PC.of(c).muted);

  /// The only uppercase text in the system.
  static TextStyle kicker(BuildContext c) => TextStyle(
        fontFamily: 'JetBrainsMono',
        fontSize: 11.5,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.5,
        color: PC.of(c).accent,
      );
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
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
    ),
    dialogTheme: DialogThemeData(backgroundColor: c.paper, surfaceTintColor: Colors.transparent),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.ink,
      contentTextStyle: TextStyle(fontFamily: 'Inter', color: c.bg),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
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
      OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: col, width: w));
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
