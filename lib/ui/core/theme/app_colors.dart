import 'package:flutter/material.dart';
import 'package:gutbook/domain/models/diary_models.dart';

class AppColors {
  AppColors._();

  static const Color canvas = Color(0xFFFAF4EB);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color ink = Color(0xFF241B13);
  static const Color mutedInk = Color(0xFF6B5F52);
  static const Color mutedBorder = Color(0xFFBFB4A6);

  static const Color waterBlue = Color(0xFFBCE0FD);
  static const Color waterGlassFill = Color(0xFF398CE6);
  static const Color breakfastYellow = Color(0xFFFAD564);
  static const Color lunchMint = Color(0xFFB8E6C7);
  static const Color snackLavender = Color(0xFFDDD3FE);
  static const Color dinnerBlue = Color(0xFFBCE0FD);

  static const Color coral = Color(0xFFEE684A);
  static const Color alertRed = Color(0xFFB94435);
  static const Color doctorBlue = Color(0xFF2F73B5);
  static const Color tapeYellow = Color(0xCCF5D36A);
  static const Color checkMint = Color(0xFFB8E6C7);

  static Color forMealType(MealType type) {
    switch (type) {
      case MealType.breakfast:
        return breakfastYellow;
      case MealType.lunch:
        return lunchMint;
      case MealType.snack:
        return snackLavender;
      case MealType.dinner:
        return dinnerBlue;
    }
  }
}
