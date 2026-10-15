import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../providers.dart';

/// Shown from the moment the KYC details are sent until an admin approves
/// them. The app moves on by itself when that happens. If the admin rejects
/// the documents, this screen says why and lets the partner send them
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
                  final partner = session.partner;
                  final rejected = partner?.kycStatus == KycStatus.rejected;
                  final reason = partner?.rejectionReason ?? '';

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
                            ? 'We could not approve your documents'
                            : 'Your documents are under review',
                        textAlign: TextAlign.center,
                        style: textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        rejected
                            ? (reason.isEmpty
                                  ? 'Please check your details and documents, '
                                        'then send them again.'
                                  : reason)
                            : 'We are checking the details and documents you '
                                  'sent. You can go on duty and take orders '
                                  'as soon as you are approved.',
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      if (rejected)
                        AppButton(
                          label: 'Update and resubmit',
                          expand: true,
                          onPressed: session.editKyc,
                        ),
                      if (supportPhone != null) ...[
                        const SizedBox(height: AppSpacing.md),
                        AppButton(
                          label: 'Contact Support',
                          variant: AppButtonVariant.secondary,
                          expand: true,
                          onPressed: () async {
                            final opened = await ref.read(launcherProvider)(
                              Uri(scheme: 'tel', path: supportPhone),
                            );
                            if (!opened) showMessage(ref, 'Call $supportPhone');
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
