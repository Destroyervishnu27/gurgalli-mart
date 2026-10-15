import 'package:flutter/material.dart';

/// Gurgalli Mart's Indian-blue palette. Every app takes its colours from here.
abstract final class AppColors {
  static const Color primary = Color(0xFF1450A3);
  static const Color primaryDark = Color(0xFF0B3A7E);
  static const Color primaryLight = Color(0xFFE3EDFA);

  /// Saffron accent, used for offers and discount badges.
  static const Color accent = Color(0xFFFF9933);

  static const Color success = Color(0xFF138808);
  static const Color error = Color(0xFFC62828);

  static const Color background = Color(0xFFF5F7FB);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE1E5EC);

  static const Color textPrimary = Color(0xFF1B2330);
  static const Color textSecondary = Color(0xFF6B7482);
  static const Color textOnPrimary = Color(0xFFFFFFFF);
}
