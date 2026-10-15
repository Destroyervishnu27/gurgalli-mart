import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../providers.dart';
import '../../widgets/admin_page.dart';
import '../orders/order_labels.dart';

enum _Filter {
  all('All'),
  retail('Retail Customers'),
  wholesale('Wholesalers'),
  pending('Pending Approval');

  const _Filter(this.label);

  final String label;

  bool matches(UserModel user) => switch (this) {
    _Filter.all => true,
    _Filter.retail => user.accountType == AccountType.customer,
    _Filter.wholesale => user.accountType == AccountType.wholesaler,
    _Filter.pending => _awaitingReview(user),
  };
}

/// A wholesaler who has sent their details and has not had a decision.
bool _awaitingReview(UserModel user) =>
    user.wholesaleApprovalStatus == WholesaleApprovalStatus.pending &&
    user.hasBusinessDetails;

String _statusLabel(UserModel user) {
  if (user.accountType == AccountType.customer) return 'Retail';
  return switch (user.wholesaleApprovalStatus) {
    WholesaleApprovalStatus.approved => 'Approved wholesaler',
    WholesaleApprovalStatus.rejected => 'Rejected',
    _ =>
      user.hasBusinessDetails ? 'Waiting for review' : 'Has not sent details',
  };
}

Color _statusColor(UserModel user) {
  if (user.accountType == AccountType.customer) return AppColors.textPrimary;
  return switch (user.wholesaleApprovalStatus) {
    WholesaleApprovalStatus.approved => AppColors.success,
    WholesaleApprovalStatus.rejected => AppColors.error,
    _ => user.hasBusinessDetails ? AppColors.accent : AppColors.textSecondary,
  };
}

/// Customer & Wholesaler User Management (Requirements doc, Admin
/// wireframe 9): every buyer account, and the wholesaler approval that
/// opens wholesale prices to a business.
class UsersScreen extends ConsumerStatefulWidget {
  const UsersScreen({super.key});

  @override
  ConsumerState<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends ConsumerState<UsersScreen> {
  _Filter _filter = _Filter.all;

  @override
  Widget build(BuildContext context) {
    return AdminPage(
      title: 'Users',
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final filter in _Filter.values)
              ChoiceChip(
                label: Text(filter.label),
                selected: _filter == filter,
                onSelected: (_) => setState(() => _filter = filter),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        AsyncPanel<List<UserModel>>(
          value: ref.watch(usersProvider),
          builder: (users) => Panel(
            child: AdminTable(
              // The status comes second, so a phone shows it without scrolling
              // the table sideways.
              columns: const ['Name', 'Status', 'Phone', 'Business'],
              empty: _filter == _Filter.pending
                  ? 'Nobody is waiting for approval.'
                  : 'No users here yet.',
              rows: [
                for (final user in users)
                  if (_filter.matches(user))
                    DataRow(
                      onSelectChanged: user.accountType == AccountType.customer
                          ? null
                          : (_) => showDialog<void>(
                              context: context,
                              builder: (context) =>
                                  _WholesalerDialog(uid: user.uid),
                            ),
                      cells: [
                        DataCell(Text(user.name.isEmpty ? '—' : user.name)),
                        DataCell(
                          StatusChip(
                            _statusLabel(user),
                            color: _statusColor(user),
                          ),
                        ),
                        DataCell(Text(user.phone)),
                        DataCell(Text(user.businessName ?? '—')),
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

/// One wholesaler: the business details and document, and the decision.
class _WholesalerDialog extends ConsumerStatefulWidget {
  const _WholesalerDialog({required this.uid});

  final String uid;

  @override
  ConsumerState<_WholesalerDialog> createState() => _WholesalerDialogState();
}

class _WholesalerDialogState extends ConsumerState<_WholesalerDialog> {
  bool _busy = false;

  Future<void> _review(UserModel user, {required bool approve}) async {
    String? reason;
    if (!approve) {
      reason = await askForReason(
        context,
        title: 'Reject ${buyerLabel(user)}?',
        hint: 'Reason, shown to the wholesaler',
        confirmLabel: 'Reject',
      );
      if (reason == null) return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(adminServiceProvider)
          .reviewWholesaler(user.uid, approve: approve, reason: reason);
      showMessage(
        ref,
        approve
            ? '${buyerLabel(user)} can now see wholesale prices.'
            : '${buyerLabel(user)} was rejected.',
      );
    } catch (error) {
      showMessage(ref, adminErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final users = ref.watch(usersProvider).value ?? const <UserModel>[];
    final user = users.where((u) => u.uid == widget.uid).firstOrNull;
    if (user == null) {
      return const AlertDialog(content: Text('This user is no longer listed.'));
    }
    final status = user.wholesaleApprovalStatus;
    final documentUrl = user.businessDocUrl ?? '';

    Widget line(String label, String? value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 140, child: Text(label, style: textTheme.bodySmall)),
          Expanded(child: Text((value ?? '').isEmpty ? '—' : value!)),
        ],
      ),
    );

    return AlertDialog(
      title: DialogHeading(
        title: buyerLabel(user),
        status: StatusChip(_statusLabel(user), color: _statusColor(user)),
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              line('Phone', user.phone),
              line('Business name', user.businessName),
              line('GSTIN', user.gstin),
              line('Business address', user.businessAddress),
              if ((user.rejectionReason ?? '').isNotEmpty &&
                  status == WholesaleApprovalStatus.rejected)
                line('Rejected because', user.rejectionReason),
              if (documentUrl.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                OutlinedButton.icon(
                  onPressed: () async {
                    final opened = await ref.read(launcherProvider)(
                      Uri.parse(documentUrl),
                    );
                    if (!opened) {
                      showMessage(ref, 'The document could not be opened.');
                    }
                  },
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: const Text('Business Document'),
                ),
              ],
              if (!user.hasBusinessDetails) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  'This wholesaler has not sent their business details yet, '
                  'so there is nothing to review.',
                  style: textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  if (user.hasBusinessDetails &&
                      status != WholesaleApprovalStatus.approved)
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () => _review(user, approve: true),
                      child: const Text('Approve'),
                    ),
                  if (user.hasBusinessDetails &&
                      status != WholesaleApprovalStatus.rejected)
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () => _review(user, approve: false),
                      child: const Text('Reject'),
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
