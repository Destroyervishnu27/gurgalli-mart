import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:theMart_shared/the_mart_shared.dart';

import '../../widgets/dark_status_bar.dart';

import '../../buyer_config.dart';
import '../../providers.dart';

/// Shown when the number that signed in belongs to the other app's kind of
/// account.
///
/// A phone number has one account with one account type, and the server
/// prices by that type. Letting a wholesaler into the Customer App would show
/// wholesale prices there, so the account is turned away to its own app.
class WrongAppScreen extends ConsumerWidget {
  const WrongAppScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final config = ref.watch(buyerConfigProvider);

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
                    config.wrongAccountTitle,
                    textAlign: TextAlign.center,
                    style: textTheme.titleLarge,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    config.wrongAccountMessage,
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
