import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_spacing.dart';
import 'brand_logo.dart';

/// The screen an app shows while it works out who is signed in.
///
/// It continues the phone's own splash screen: the same [color] and the
/// same logo, so opening the app does not flash from one look to another.
/// If loading failed it says so and offers [onRetry] instead of leaving the
/// person stuck.
class BrandSplash extends StatelessWidget {
  const BrandSplash({
    super.key,
    required this.color,
    this.tagline,
    this.failed = false,
    this.onRetry,
  });

  /// The app's brand colour, the same one its native splash screen uses.
  final Color color;

  /// A line under the logo, if the app has one.
  final String? tagline;

  final bool failed;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    const onColor = Colors.white;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: color,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    BrandAssets.splashLogo,
                    width: 240,
                    height: 240,
                    // Widget tests and previews run without an app's assets.
                    errorBuilder: (context, error, stackTrace) => Text(
                      'GURGALLI MART',
                      style: textTheme.headlineMedium?.copyWith(
                        color: onColor,
                      ),
                    ),
                  ),
                  if (tagline != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      tagline!,
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        color: onColor.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xxl),
                  if (failed) ...[
                    Text(
                      'We could not connect. Check your internet and try again.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(color: onColor),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    FilledButton(
                      onPressed: onRetry,
                      style: FilledButton.styleFrom(
                        backgroundColor: onColor,
                        foregroundColor: color,
                      ),
                      child: const Text('Try again'),
                    ),
                  ] else
                    const SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: onColor,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
