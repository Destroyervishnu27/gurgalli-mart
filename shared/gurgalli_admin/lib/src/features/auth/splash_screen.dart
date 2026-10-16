import 'package:flutter/material.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

/// The Admin app's colour, the same one its icon and the phone's splash
/// screen use (`flutter_native_splash` in the Admin Mobile pubspec.yaml).
const adminBrandColor = AppColors.adminNavy;

/// Shown for the moment it takes to work out who is signed in.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const BrandSplash(color: adminBrandColor);
  }
}
