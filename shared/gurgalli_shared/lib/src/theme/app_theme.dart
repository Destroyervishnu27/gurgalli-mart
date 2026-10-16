import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_spacing.dart';
import 'brand_colors.dart';
import 'app_typography.dart';

/// The Material 3 theme every app passes to `MaterialApp(theme: ...)`.
abstract final class AppTheme {
  /// The theme in the Customer App's blue, for previews and tests.
  static ThemeData get light => forBrand(AppColors.primary);

  /// The theme in an app's own brand colour, the one in its logo.
  static ThemeData forBrand(Color brand) {
    final brandColors = BrandColors.of(brand);
    final colorScheme = ColorScheme.fromSeed(
      seedColor: brand,
      primary: brand,
      primaryContainer: brandColors.light,
      onPrimary: AppColors.textOnPrimary,
      secondary: AppColors.accent,
      error: AppColors.error,
      surface: AppColors.surface,
    );
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
    );
    const buttonPadding = EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.md,
    );
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      borderSide: const BorderSide(color: AppColors.border),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      extensions: [brandColors],
      scaffoldBackgroundColor: AppColors.background,
      textTheme: AppTypography.textTheme,
      dividerColor: AppColors.border,
      appBarTheme: AppBarTheme(
        backgroundColor: brand,
        foregroundColor: AppColors.textOnPrimary,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: buttonShape,
          padding: buttonPadding,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: buttonShape,
          padding: buttonPadding,
          side: BorderSide(color: brand),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        border: inputBorder,
        enabledBorder: inputBorder,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
      ),
    );
  }
}
