import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// Tema global escuro do OnSupport.
class AppTheme {
  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.primaryButton,
        surface: AppColors.cardBackground,
        error: AppColors.error,
        onSurface: AppColors.textWhite,
      ),
      scaffoldBackgroundColor: AppColors.background,
    );
  }

  static ThemeData get lightTheme => darkTheme;
}
