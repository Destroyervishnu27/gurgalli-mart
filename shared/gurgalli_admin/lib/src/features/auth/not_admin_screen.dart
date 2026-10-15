import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../providers.dart';

/// Shown to an account that signed in but is not an admin.
class NotAdminScreen extends ConsumerWidget {
  const NotAdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final textTheme = Theme.of(context).textTheme;

    return DarkStatusBar(
      child: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.lock_outline,
                    size: 56,
                    color: AppColors.primary,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'This account is not an admin',
                    textAlign: TextAlign.center,
                    style: textTheme.titleLarge,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    '${session.email ?? 'This account'} does not have access '
                    'to the admin panel. Ask the owner to give it access, '
                    'then sign in again.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  AppButton(label: 'Sign out', onPressed: session.signOut),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
