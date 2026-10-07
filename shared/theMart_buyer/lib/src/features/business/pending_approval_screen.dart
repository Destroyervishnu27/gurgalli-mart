import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:theMart_shared/the_mart_shared.dart';

import '../../orders/order_providers.dart';
import '../../providers.dart';
import '../../widgets/dark_status_bar.dart';

/// The number wholesalers can call for help, once the admin has set one.
final supportPhoneProvider = StreamProvider<String?>(
  (ref) => ref.watch(settingsRepositoryProvider).watchSupportPhone(),
);

/// Pending Admin Approval (Requirements doc, Wholesaler wireframe 5): shown
/// from the moment the business details are sent until an admin approves
/// them. The app moves on by itself when that happens. If the admin rejects
/// the documents, this screen says why and lets the wholesaler send them
/// again.
class PendingApprovalScreen extends ConsumerWidget {
  const PendingApprovalScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final supportPhone = ref.watch(supportPhoneProvider).value;
    final textTheme = Theme.of(context).textTheme;

    return DarkStatusBar(
      child: Scaffold(
        backgroundColor: AppColors.surface,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: ListenableBuilder(
                listenable: session,
                builder: (context, _) {
                  final user = session.user;
                  final rejected =
                      user?.wholesaleApprovalStatus ==
                      WholesaleApprovalStatus.rejected;
                  final reason = user?.rejectionReason ?? '';

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 112,
                        height: 112,
                        decoration: const BoxDecoration(
                          color: AppColors.primaryLight,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          rejected
                              ? Icons.assignment_late_outlined
                              : Icons.hourglass_top_rounded,
                          size: 56,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      Text(
                        rejected
                            ? 'We could not approve your account'
                            : 'Your account is under review',
                        textAlign: TextAlign.center,
                        style: textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        rejected
                            ? (reason.isEmpty
                                  ? 'Please check your business details and '
                                        'document, then send them again.'
                                  : reason)
                            : 'We are checking the business details and '
                                  'document you sent. Wholesale prices and '
                                  'ordering open as soon as you are approved.',
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (!rejected) ...[
                        const SizedBox(height: AppSpacing.lg),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.sm,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(
                              AppSpacing.radiusLg,
                            ),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Text(
                            "We'll notify you once approved "
                            '(usually within 24 hours)',
                            textAlign: TextAlign.center,
                            style: textTheme.labelLarge,
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.xl),
                      if (rejected)
                        AppButton(
                          label: 'Update and resubmit',
                          expand: true,
                          onPressed: session.editBusinessDetails,
                        ),
                      if (supportPhone != null) ...[
                        const SizedBox(height: AppSpacing.md),
                        AppButton(
                          label: 'Contact Support',
                          variant: AppButtonVariant.secondary,
                          expand: true,
                          onPressed: () async {
                            final messenger = ScaffoldMessenger.of(context);
                            final opened = await ref.read(dialerProvider)(
                              supportPhone,
                            );
                            if (!opened) {
                              messenger.showSnackBar(
                                SnackBar(content: Text('Call $supportPhone')),
                              );
                            }
                          },
                        ),
                      ],
                      const SizedBox(height: AppSpacing.sm),
                      AppButton(
                        label: 'Sign out',
                        variant: AppButtonVariant.text,
                        onPressed: session.signOut,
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
