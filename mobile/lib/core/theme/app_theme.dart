import 'package:flutter/material.dart';

/// Low-saturation, warm & organic design system.
class AppColors {
  static const Color canvas = Color(0xFFF4F3EE); // Page background
  static const Color surface = Color(0xFFFFFFFF); // Elevated card surface
  static const Color well = Color(0xFFF6F5F0); // Inner well / secondary surface
  static const Color chip = Color(0xFFF0EFEA); // Chip / tag background
  static const Color border = Color(0xFFE4E2DA); // Hairline borders & dividers

  static const Color primary = Color(0xFF50574A); // Muted deep olive / sage
  static const Color primaryPressed = Color(0xFF42483D);

  static const Color ink = Color(0xFF2C2E2B); // Primary text (soft charcoal)
  static const Color textSecondary = Color(0xFF6B6D67); // Subheadlines, nav, body
  static const Color textMuted = Color(0xFF8A8C85); // Eyebrow labels & captions

  // Subtle status / category dots
  static const Color dotTerracotta = Color(0xFFC86A50);
  static const Color dotPlum = Color(0xFF7E7B9C);
  static const Color dotBlue = Color(0xFF6B8AA3);
  static const Color dotSage = Color(0xFF6A8068);
}

class AppText {
  /// Serif font for user-generated content, explanations, and flashcards.
  static const List<String> serifFallback = ['Georgia', 'Times New Roman', 'serif'];

  static TextStyle eyebrow({Color color = AppColors.textMuted}) => TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.88, // ~0.08em
        color: color,
      );

  static TextStyle serifBody({
    double fontSize = 15,
    double height = 1.62,
    Color color = AppColors.ink,
    FontWeight weight = FontWeight.w400,
  }) =>
      TextStyle(
        fontFamily: 'Georgia',
        fontFamilyFallback: serifFallback,
        fontSize: fontSize,
        height: height,
        color: color,
        fontWeight: weight,
      );

  static TextStyle wordmark({double fontSize = 24}) => TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        color: AppColors.ink,
      );
}

class AppTheme {
  static ThemeData get lightTheme {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.canvas,
      colorScheme: const ColorScheme.light(
        primary: AppColors.primary,
        secondary: AppColors.dotBlue,
        surface: AppColors.surface,
        error: AppColors.dotTerracotta,
        onPrimary: Color(0xFFFFFFFF),
        onSecondary: Color(0xFFFFFFFF),
        onSurface: AppColors.ink,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.ink,
        displayColor: AppColors.ink,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.canvas,
        foregroundColor: AppColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        hintStyle: const TextStyle(
          color: AppColors.textMuted,
          fontWeight: FontWeight.w400,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          shadowColor: Colors.transparent,
          minimumSize: const Size(double.infinity, 50),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.ink,
          elevation: 0,
          side: const BorderSide(color: AppColors.border, width: 1),
          minimumSize: const Size(double.infinity, 50),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return AppColors.primary;
          return AppColors.surface;
        }),
        side: const BorderSide(color: AppColors.border, width: 1.2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.ink,
        contentTextStyle: const TextStyle(color: AppColors.canvas, fontSize: 13.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
