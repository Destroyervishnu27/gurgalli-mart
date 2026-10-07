import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:theMart_shared/the_mart_shared.dart';

import '../../widgets/dark_status_bar.dart';

import '../../buyer_config.dart';
import '../../providers.dart';
import '../../session/session_controller.dart';
import '../../widgets/brand_logo.dart';

/// Shown while the session loads (Requirements doc, wireframe 1). If loading
/// fails it offers a retry instead of leaving the shopper stuck.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final textTheme = Theme.of(context).textTheme;

    return DarkStatusBar(
      child: Scaffold(
        backgroundColor: AppColors.surface,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: ListenableBuilder(
                listenable: session,
                builder: (context, _) {
                  final failed = session.status == SessionStatus.failed;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const BrandLogo(size: 96),
                      const SizedBox(height: AppSpacing.lg),
                      Text('THE MART', style: textTheme.headlineMedium),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        ref.watch(buyerConfigProvider).tagline,
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxl),
                      if (failed) ...[
                        Text(
                          'We could not connect. Check your internet and try again.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        AppButton(label: 'Try again', onPressed: session.retry),
                      ] else
                        const SizedBox.square(
                          dimension: 24,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
