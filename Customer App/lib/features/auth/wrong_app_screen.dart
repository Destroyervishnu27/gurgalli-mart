import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:theMart_shared/the_mart_shared.dart';

import '../../widgets/dark_status_bar.dart';

import '../../providers.dart';

/// Shown when the number that signed in belongs to a wholesaler account.
///
/// A phone number has one account with one account type. Letting a
/// wholesaler into this app would show them wholesale prices here, so they
/// are turned away to the Wholesaler app instead.
class WrongAppScreen extends ConsumerWidget {
  const WrongAppScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;

    return DarkStatusBar(
      child: Scaffold(
        backgroundColor: AppColors.surface,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.store_mall_directory_outlined,
                    size: 72,
                    color: AppColors.primary,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'This number is a wholesale account',
                    textAlign: TextAlign.center,
                    style: textTheme.titleLarge,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Please use “The Mart Wholesaler” app to shop with this '
                    'number, or sign in here with a different number.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  AppButton(
                    label: 'Use a different number',
                    expand: true,
                    onPressed: ref.read(sessionProvider).signOut,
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
