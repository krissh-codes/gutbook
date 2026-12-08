import 'package:flutter/material.dart';
import 'package:gutbook/ui/core/theme/app_colors.dart';

class AppTheme {
  AppTheme._();

  static ThemeData build() {
    const baseTextTheme = TextTheme(
      headlineLarge: TextStyle(
        fontFamily: 'Fredoka',
        fontSize: 33,
        fontWeight: FontWeight.w700,
        color: AppColors.ink,
        letterSpacing: -0.3,
        height: 1.15,
      ),
      headlineMedium: TextStyle(
        fontFamily: 'Fredoka',
        fontSize: 29,
        fontWeight: FontWeight.w700,
        color: AppColors.ink,
        letterSpacing: -0.2,
        height: 1.2,
      ),
      titleLarge: TextStyle(
        fontFamily: 'Fredoka',
        fontSize: 19,
        fontWeight: FontWeight.w700,
        color: AppColors.ink,
      ),
      titleMedium: TextStyle(
        fontFamily: 'Fredoka',
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: AppColors.ink,
      ),
      bodyLarge: TextStyle(
        fontFamily: 'Fredoka',
        fontSize: 15.5,
        fontWeight: FontWeight.w500,
        color: AppColors.ink,
      ),
      bodyMedium: TextStyle(
        fontFamily: 'Fredoka',
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: AppColors.ink,
      ),
      bodySmall: TextStyle(
        fontFamily: 'Fredoka',
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        color: AppColors.mutedInk,
      ),
      labelLarge: TextStyle(
        fontFamily: 'Fredoka',
        fontSize: 15.5,
        fontWeight: FontWeight.w600,
        color: AppColors.ink,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Fredoka',
      scaffoldBackgroundColor: AppColors.canvas,
      colorScheme: const ColorScheme.light(
        primary: AppColors.coral,
        onPrimary: AppColors.ink,
        secondary: AppColors.breakfastYellow,
        onSecondary: AppColors.ink,
        surface: AppColors.surface,
        onSurface: AppColors.ink,
        error: AppColors.alertRed,
      ),
      textTheme: baseTextTheme,
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.ink,
        contentTextStyle: const TextStyle(
          fontFamily: 'Fredoka',
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: AppColors.canvas,
        ),
        actionTextColor: AppColors.breakfastYellow,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }
}
