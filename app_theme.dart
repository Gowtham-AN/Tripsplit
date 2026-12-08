import 'package:flutter/material.dart';

/// Editorial Field-Journal & Travel Ledger Design System.
/// Warm alabaster paper surfaces, crisp 1px borders, burnt terracotta accents,
/// and strict tabular figures for financial accuracy.
class AppColors {
  AppColors._();

  static const Color canvas = Color(0xFFF7F5F0);
  static const Color paper = Color(0xFFFFFFFF);
  static const Color sand = Color(0xFFEFECE4);
  static const Color sandDark = Color(0xFFE4DED2);
  static const Color border = Color(0xFFE2DDD1);
  static const Color borderStrong = Color(0xFFCFC8B8);

  static const Color ink = Color(0xFF18181B);
  static const Color inkSecondary = Color(0xFF57534E);
  static const Color inkMuted = Color(0xFF8A8277);

  static const Color terracotta = Color(0xFFC84B31);
  static const Color terracottaSoft = Color(0xFFF9EAE6);
  static const Color terracottaDark = Color(0xFFA33923);

  static const Color pine = Color(0xFF1E6F50);
  static const Color pineSoft = Color(0xFFE8F3EE);

  static const Color rust = Color(0xFFB83227);
  static const Color rustSoft = Color(0xFFFCECEA);

  static const Color ochre = Color(0xFFB47019);
  static const Color ochreSoft = Color(0xFFFAF1E1);

  static const Color slateBlue = Color(0xFF2B5B84);
  static const Color slateBlueSoft = Color(0xFFEAF1F7);

  static const List<Color> chartPalette = [
    Color(0xFFC84B31), // stay / terracotta
    Color(0xFF1E6F50), // food / pine
    Color(0xFF2B5B84), // transport / slate blue
    Color(0xFFB47019), // activities / ochre
    Color(0xFF7B4B6A), // shopping / plum
    Color(0xFF6B655E), // other / stone
  ];
}

class AppText {
  AppText._();

  static const String displayFont = 'Fraunces';
  static const String uiFont = 'Plus Jakarta Sans';
  static const String monoFont = 'JetBrains Mono';

  static TextStyle display(double size, {FontWeight weight = FontWeight.w600, Color color = AppColors.ink}) {
    return TextStyle(
      fontFamily: displayFont,
      fontFamilyFallback: const ['Georgia', 'serif'],
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: -0.02 * size,
      height: 1.15,
    );
  }

  static TextStyle labelMicro({Color color = AppColors.inkMuted}) {
    return TextStyle(
      fontFamily: uiFont,
      fontFamilyFallback: const ['sans-serif'],
      fontSize: 11,
      fontWeight: FontWeight.w700,
      color: color,
      letterSpacing: 0.9,
      height: 1.2,
    );
  }

  static TextStyle money(double size, {FontWeight weight = FontWeight.w600, Color color = AppColors.ink}) {
    return TextStyle(
      fontFamily: monoFont,
      fontFamilyFallback: const ['monospace'],
      fontSize: size,
      fontWeight: weight,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
      letterSpacing: -0.3,
    );
  }
}

class AppTheme {
  AppTheme._();

  static ThemeData build() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: AppText.uiFont,
      scaffoldBackgroundColor: AppColors.canvas,
      colorScheme: const ColorScheme.light(
        primary: AppColors.terracotta,
        onPrimary: Colors.white,
        secondary: AppColors.pine,
        onSecondary: Colors.white,
        surface: AppColors.paper,
        onSurface: AppColors.ink,
        error: AppColors.rust,
        onError: Colors.white,
        outline: AppColors.border,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.paper,
        foregroundColor: AppColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: AppColors.paper,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.paper,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.terracotta, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.rust),
        ),
        labelStyle: const TextStyle(color: AppColors.inkSecondary, fontSize: 13),
        hintStyle: const TextStyle(color: AppColors.inkMuted, fontSize: 13),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.terracotta,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.ink,
          backgroundColor: AppColors.paper,
          side: const BorderSide(color: AppColors.borderStrong),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.terracotta,
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.paper,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.ink,
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );

    return base;
  }
}
