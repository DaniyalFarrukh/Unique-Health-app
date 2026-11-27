import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

// UI direction refined following unslop (CC BY 4.0, @heydamir):
// quiet tinted-neutral chrome, single cobalt accent, 4px spacing, tabular numbers.
class ScaleColors {
  ScaleColors._();

  static const Color primary = Color(0xFF3662F5);
  static const Color primarySoft = Color(0xFFEEF3FF);

  static const Color backgroundLight = Color(0xFFF6F7F9);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color tileLight = Color(0xFFF1F5F9);
  static const Color hairlineLight = Color(0x140F172A);

  static const Color backgroundDark = Color(0xFF0E1117);
  static const Color surfaceDark = Color(0xFF181C24);
  static const Color tileDark = Color(0xFF212631);
  static const Color hairlineDark = Color(0x1AFFFFFF);

  static const Color textPrimaryLight = Color(0xFF111827);
  static const Color textMuted = Color(0xFF64748B);
  static const Color textPrimaryDark = Color(0xFFF1F5F9);

  // Semantic gauge statuses
  static const Color statusLow = Color(0xFFD97706);
  static const Color statusStandard = Color(0xFF059669);
  static const Color statusSlightlyHigh = Color(0xFFEA580C);
  static const Color statusHigh = Color(0xFFDC2626);
  static const Color statusInfo = Color(0xFF0284C7);
}

const TextStyle kTabularStyle = TextStyle(
  fontFeatures: [FontFeature.tabularFigures()],
);

class AppTheme {
  AppTheme._();

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final bg = isDark ? ScaleColors.backgroundDark : ScaleColors.backgroundLight;
    final surface = isDark ? ScaleColors.surfaceDark : ScaleColors.surfaceLight;
    final hairline =
        isDark ? ScaleColors.hairlineDark : ScaleColors.hairlineLight;
    final fg = isDark ? ScaleColors.textPrimaryDark : ScaleColors.textPrimaryLight;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.android: ZoomPageTransitionsBuilder(),
        },
      ),
      colorScheme: ColorScheme.fromSeed(
        seedColor: ScaleColors.primary,
        primary: ScaleColors.primary,
        surface: surface,
        brightness: brightness,
      ),
      scaffoldBackgroundColor: bg,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        foregroundColor: fg,
        titleTextStyle: TextStyle(
          color: fg,
          fontSize: 17,
          fontWeight: FontWeight.w600,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: hairline, width: 1),
        ),
      ),
      dividerTheme: DividerThemeData(color: hairline, thickness: 1, space: 1),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: ScaleColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          side: BorderSide(color: hairline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
      ),
    );
  }
}
