import 'package:flutter/material.dart';

import 'app_colors.dart';

/// The running app's brand colour, with a darker and a lighter shade of it,
/// carried on the theme so that shared screens take the colour of whichever
/// app they are in.
@immutable
class BrandColors extends ThemeExtension<BrandColors> {
  const BrandColors({
    required this.primary,
    required this.dark,
    required this.light,
  });

  /// Works out the darker and lighter shades from [primary].
  factory BrandColors.of(Color primary) => BrandColors(
    primary: primary,
    dark: Color.lerp(primary, Colors.black, 0.3)!,
    light: Color.lerp(primary, Colors.white, 0.88)!,
  );

  /// The brand colour itself: app bars, buttons, selected items.
  final Color primary;

  /// For gradients and pressed states.
  final Color dark;

  /// A pale tint, for selected backgrounds and icon circles.
  final Color light;

  @override
  BrandColors copyWith({Color? primary, Color? dark, Color? light}) =>
      BrandColors(
        primary: primary ?? this.primary,
        dark: dark ?? this.dark,
        light: light ?? this.light,
      );

  @override
  BrandColors lerp(BrandColors? other, double t) {
    if (other == null) return this;
    return BrandColors(
      primary: Color.lerp(primary, other.primary, t)!,
      dark: Color.lerp(dark, other.dark, t)!,
      light: Color.lerp(light, other.light, t)!,
    );
  }
}

extension BrandColorsOfContext on BuildContext {
  /// The running app's brand colours.
  BrandColors get brand =>
      Theme.of(this).extension<BrandColors>() ??
      BrandColors.of(AppColors.primary);
}
