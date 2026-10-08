import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:theMart_shared/the_mart_shared.dart';

import '../../providers.dart';
import '../../widgets/admin_page.dart';

String _kycLabel(DeliveryPartnerModel partner) => switch (partner.kycStatus) {
  KycStatus.approved => 'Approved',
  KycStatus.rejected => 'Rejected',
  KycStatus.pending =>
    partner.hasKycDetails ? 'Waiting for review' : 'Has not sent documents',
};

Color _kycColor(DeliveryPartnerModel partner) => switch (partner.kycStatus) {
  KycStatus.approved => AppColors.success,
  KycStatus.rejected => AppColors.error,
  KycStatus.pending =>
    partner.hasKycDetails ? AppColors.accent : AppColors.textSecondary,
};

/// Delivery Partner Management (Requirements doc, Admin wireframe 8): KYC
/// review, what each partner is owed and is holding, and their payout
/// requests.
class PartnersScreen extends ConsumerWidget {
  const PartnersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final partners =
        ref.watch(partnersProvider).value ?? const <DeliveryPartnerModel>[];
    final names = {for (final partner in partners) partner.id: partner.name};

    Future<void> settle(
      WithdrawalModel withdrawal, {
      required bool paid,
    }) async {
      final name = names[withdrawal.partnerId] ?? 'the partner';
      final agreed = await confirm(
        context,
        title: paid ? 'Mark as paid?' : 'Turn down this request?',
        message: paid
            ? 'Do this after sending ${formatPrice(withdrawal.amount)} to '
                  "$name's bank account. The panel does not move any money."
            : 'The ${formatPrice(withdrawal.amount)} is not returned to '
                  "$name's balance automatically.",
        confirmLabel: paid ? 'Mark Paid' : 'Turn Down',
      );
      if (!agreed) return;
      try {
        await ref
            .read(withdrawalRepositoryProvider)
            .settle(withdrawal.id, paid: paid);
        showMessage(ref, paid ? 'Marked as paid.' : 'Request turned down.');
      } catch (_) {
        showMessage(ref, 'We could not update the request. Please try again.');
      }
    }

    return AdminPage(
      title: 'Delivery Partners',
      children: [
        AsyncPanel<List<DeliveryPartnerModel>>(
          value: ref.watch(partnersProvider),
          builder: (partners) => Panel(
            child: AdminTable(
              columns: const [
                'Partner',
                'Phone',
                'KYC',
                'Duty',
                'Deliveries',
                'Earnings due',
                'Cash held',
              ],
              empty: 'No delivery partners have signed up yet.',
              rows: [
                for (final partner in partners)
                  DataRow(
                    onSelectChanged: (_) => showDialog<void>(
                      context: context,
                      builder: (context) =>
                          _PartnerDialog(partnerId: partner.id),
                    ),
                    cells: [
                      DataCell(
                        Text(
                          partner.name.isEmpty ? '(no name yet)' : partner.name,
                        ),
                      ),
                      DataCell(Text(partner.phone)),
                      DataCell(
                        StatusChip(
                          _kycLabel(partner),
                          color: _kycColor(partner),
                        ),
                      ),
                      DataCell(Text(partner.isOnline ? 'On duty' : 'Off duty')),
                      DataCell(Text('${partner.deliveredCount}')),
                      DataCell(Text(formatPrice(partner.balance))),
                      DataCell(Text(formatPrice(partner.cashInHand))),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        AsyncPanel<List<WithdrawalModel>>(
          value: ref.watch(withdrawalsProvider),
          builder: (withdrawals) => Panel(
            title: 'Payout Requests',
            child: AdminTable(
              columns: const ['Partner', 'Amount', 'Requested', 'Status', ''],
              empty: 'No payout requests.',
              rows: [
                for (final withdrawal in withdrawals.take(50))
                  DataRow(
                    cells: [
                      DataCell(Text(names[withdrawal.partnerId] ?? 'Unknown')),
                      DataCell(Text(formatPrice(withdrawal.amount))),
                      DataCell(
                        Text(
                          withdrawal.createdAt == null
                              ? '—'
                              : MaterialLocalizations.of(context)
                                    .formatMediumDate(withdrawal.createdAt!),
                        ),
                      ),
                      DataCell(switch (withdrawal.status) {
                        WithdrawalStatus.requested => const StatusChip(
                          'To pay',
                          color: AppColors.accent,
                        ),
                        WithdrawalStatus.paid => const StatusChip(
                          'Paid',
                          color: AppColors.success,
                        ),
                        WithdrawalStatus.rejected => const StatusChip(
                          'Turned down',
                          color: AppColors.error,
                        ),
                      }),
                      DataCell(
                        withdrawal.status != WithdrawalStatus.requested
                            ? const SizedBox.shrink()
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TextButton(
                                    onPressed: () =>
                                        settle(withdrawal, paid: true),
                                    child: const Text('Mark Paid'),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        settle(withdrawal, paid: false),
                                    child: const Text('Turn Down'),
                                  ),
                                ],
                              ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// One partner: what they sent in, and the decisions about them.
class _PartnerDialog extends ConsumerStatefulWidget {
  const _PartnerDialog({required this.partnerId});

  final String partnerId;

  @override
  ConsumerState<_PartnerDialog> createState() => _PartnerDialogState();
}

class _PartnerDialogState extends ConsumerState<_PartnerDialog> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      showMessage(ref, done);
    } catch (error) {
      showMessage(ref, adminErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(String url) async {
    final opened = await ref.read(launcherProvider)(Uri.parse(url));
    if (!opened) showMessage(ref, 'The document could not be opened.');
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final partners =
        ref.watch(partnersProvider).value ?? const <DeliveryPartnerModel>[];
    final partner = partners.where((p) => p.id == widget.partnerId).firstOrNull;
    if (partner == null) {
      return const AlertDialog(
        content: Text('This partner is no longer listed.'),
      );
    }
    final admin = ref.read(adminServiceProvider);
    final bank = partner.bank;

    Widget line(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 140, child: Text(label, style: textTheme.bodySmall)),
          Expanded(child: Text(value.isEmpty ? '—' : value)),
        ],
      ),
    );

    return AlertDialog(
      title: Row(
        children: [
          Expanded(
            child: Text(partner.name.isEmpty ? partner.phone : partner.name),
          ),
          StatusChip(_kycLabel(partner), color: _kycColor(partner)),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              line('Phone', partner.phone),
              line(
                'Vehicle',
                [
                  partner.vehicleType ?? '',
                  partner.vehicleNumber ?? '',
                ].where((part) => part.isNotEmpty).join(' • '),
              ),
              line('Account holder', bank?.accountHolder ?? ''),
              line('Account number', bank?.accountNumber ?? ''),
              line('IFSC', bank?.ifsc ?? ''),
              if ((partner.rejectionReason ?? '').isNotEmpty)
                line('Rejected because', partner.rejectionReason!),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  if ((partner.idProofUrl ?? '').isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () => _open(partner.idProofUrl!),
                      icon: const Icon(Icons.open_in_new, size: 18),
                      label: const Text('Identity Proof'),
                    ),
                  if ((partner.vehicleDocUrl ?? '').isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () => _open(partner.vehicleDocUrl!),
                      icon: const Icon(Icons.open_in_new, size: 18),
                      label: const Text('Vehicle Document'),
                    ),
                ],
              ),
              const Divider(height: AppSpacing.xl),
              line('Deliveries', '${partner.deliveredCount}'),
              line('Earnings due', formatPrice(partner.balance)),
              line('Cash held', formatPrice(partner.cashInHand)),
              const SizedBox(height: AppSpacing.lg),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  if (partner.hasKycDetails && !partner.isApproved)
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () => _run(
                              () => admin.reviewDeliveryPartner(
                                partner.id,
                                approve: true,
                              ),
                              '${partner.name} is approved.',
                            ),
                      child: const Text('Approve'),
                    ),
                  if (partner.hasKycDetails &&
                      partner.kycStatus != KycStatus.rejected)
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () async {
                              final reason = await askForReason(
                                context,
                                title: 'Reject ${partner.name}?',
                                hint: 'Reason, shown to the partner',
                                confirmLabel: 'Reject',
                              );
                              if (reason == null) return;
                              await _run(
                                () => admin.reviewDeliveryPartner(
                                  partner.id,
                                  approve: false,
                                  reason: reason,
                                ),
                                '${partner.name} was rejected.',
                              );
                            },
                      child: const Text('Reject'),
                    ),
                  if (partner.cashInHand > 0)
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () async {
                              final agreed = await confirm(
                                context,
                                title: 'Cash received?',
                                message:
                                    'Confirm that ${partner.name} has handed '
                                    'in ${formatPrice(partner.cashInHand)}.',
                                confirmLabel: 'Cash Received',
                              );
                              if (!agreed) return;
                              await _run(
                                () => ref
                                    .read(partnerRepositoryProvider)
                                    .settleCash(partner.id),
                                'Cash recorded as received.',
                              );
                            },
                      child: const Text('Cash Received'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
