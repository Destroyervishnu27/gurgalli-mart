import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../providers.dart';

/// Earnings & Withdraw (Requirements doc, Delivery Boy wireframe 6): the
/// balance earned and not yet paid out, and a request to have some of it
/// paid to the partner's bank account. An admin makes the payment; nothing
/// is transferred from the app.
class EarningsScreen extends ConsumerStatefulWidget {
  const EarningsScreen({super.key});

  @override
  ConsumerState<EarningsScreen> createState() => _EarningsScreenState();
}

class _EarningsScreenState extends ConsumerState<EarningsScreen> {
  final _amountController = TextEditingController();
  bool _requesting = false;
  String? _error;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _withdraw(double balance) async {
    final amount = int.tryParse(_amountController.text.trim());
    final String? error;
    if (amount == null || amount < 1) {
      error = 'Enter an amount in whole rupees.';
    } else if (amount > balance) {
      error = 'That is more than your available balance.';
    } else {
      error = null;
    }
    setState(() => _error = error);
    if (error != null) return;

    FocusScope.of(context).unfocus();
    setState(() => _requesting = true);
    try {
      await ref.read(deliveryServiceProvider).requestWithdrawal(amount!);
      _amountController.clear();
      showMessage(
        ref,
        'Withdrawal of ${formatPrice(amount)} requested. '
        'It will be paid to your bank account.',
      );
    } catch (failure) {
      if (mounted) setState(() => _error = deliveryErrorMessage(failure));
    } finally {
      if (mounted) setState(() => _requesting = false);
    }
  }

  static String _statusLabel(WithdrawalStatus status) => switch (status) {
    WithdrawalStatus.requested => 'Processing',
    WithdrawalStatus.paid => 'Paid',
    WithdrawalStatus.rejected => 'Not paid',
  };

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final textTheme = Theme.of(context).textTheme;
    final localizations = MaterialLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('My Earnings')),
      body: ListenableBuilder(
        listenable: session,
        builder: (context, _) {
          final partner = session.partner;
          if (partner == null) return const SizedBox.shrink();
          final bank = partner.bank;
          final withdrawals =
              ref.watch(withdrawalsProvider(partner.id)).value ?? const [];

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    children: [
                      Text('Available balance', style: textTheme.bodyMedium),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        formatPrice(partner.balance),
                        style: textTheme.headlineLarge,
                      ),
                    ],
                  ),
                ),
              ),
              if (partner.cashInHand > 0)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.payments_outlined),
                    title: const Text('Cash to hand in at the store'),
                    subtitle: const Text('Collected from customers'),
                    trailing: Text(
                      formatPrice(partner.cashInHand),
                      style: textTheme.titleMedium,
                    ),
                  ),
                ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _amountController,
                enabled: !_requesting,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(7),
                ],
                decoration: InputDecoration(
                  hintText: 'Enter amount to withdraw',
                  prefixText: '₹ ',
                  errorText: _error,
                  errorMaxLines: 2,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Withdraw to', style: textTheme.titleMedium),
              const Divider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.account_balance_outlined),
                title: Text(bank?.accountHolder ?? 'No bank account'),
                subtitle: bank == null
                    ? null
                    : Text('${bank.maskedAccountNumber} • ${bank.ifsc}'),
                trailing: bank == null
                    ? null
                    : const Chip(
                        label: Text('Default'),
                        visualDensity: VisualDensity.compact,
                      ),
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: 'Withdraw Now',
                expand: true,
                isLoading: _requesting,
                onPressed: partner.balance >= 1 && bank != null
                    ? () => _withdraw(partner.balance)
                    : null,
              ),
              if (withdrawals.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xl),
                Text('Recent withdrawals', style: textTheme.titleMedium),
                const Divider(),
                for (final withdrawal in withdrawals.take(10))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(formatPrice(withdrawal.amount)),
                    subtitle: withdrawal.createdAt == null
                        ? null
                        : Text(
                            localizations.formatMediumDate(
                              withdrawal.createdAt!,
                            ),
                          ),
                    trailing: Text(
                      _statusLabel(withdrawal.status),
                      style: textTheme.labelLarge,
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}
