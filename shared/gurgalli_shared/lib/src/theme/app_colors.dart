import 'package:flutter/material.dart';

/// Gurgalli Mart's palette. Every app takes its colours from here.
///
/// Each app has its own brand colour, the one in its logo and splash screen;
/// screens read it from the theme with `context.brand`, never from here.
abstract final class AppColors {
  /// The Customer App's blue, and the colour of anything outside an app
  /// (previews, tests).
  static const Color primary = customerBlue;

  static const Color customerBlue = Color(0xFF1747A6);
  static const Color wholesalePurple = Color(0xFF6A2C91);
  static const Color partnerGreen = Color(0xFF0F7A4A);
  static const Color adminNavy = Color(0xFF1B2236);

  /// The orange dot in the logo, used for offers and discount badges.
  static const Color accent = Color(0xFFF5A524);

  static const Color success = Color(0xFF138808);
  static const Color error = Color(0xFFC62828);

  static const Color background = Color(0xFFF5F7FB);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE1E5EC);

  static const Color textPrimary = Color(0xFF1B2330);
  static const Color textSecondary = Color(0xFF6B7482);
  static const Color textOnPrimary = Color(0xFFFFFFFF);
}
