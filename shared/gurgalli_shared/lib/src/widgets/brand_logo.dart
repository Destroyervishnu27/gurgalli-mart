import 'package:flutter/material.dart';

import '../theme/brand_colors.dart';
import '../theme/app_colors.dart';

/// Where every app keeps its own copy of the brand artwork. The paths are
/// the same in each app, so shared widgets can show the running app's logo
/// without being told which app they are in. Each app lists both files
/// under `flutter: assets:` in its pubspec.
abstract final class BrandAssets {
  /// The square app icon, in the app's own colour.
  static const icon = 'assets/icon/app_icon.png';

  /// The white logo with the app's name, for use on the app's colour.
  static const splashLogo = 'assets/splash/splash_logo.png';
}

/// The running app's icon, with rounded corners.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 72});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.24),
      child: Image.asset(
        BrandAssets.icon,
        width: size,
        height: size,
        // Widget tests and previews run without an app's assets.
        errorBuilder: (context, error, stackTrace) => Container(
          width: size,
          height: size,
          color: context.brand.primary,
          child: Icon(
            Icons.storefront_rounded,
            size: size * 0.56,
            color: AppColors.textOnPrimary,
          ),
        ),
      ),
    );
  }
}
