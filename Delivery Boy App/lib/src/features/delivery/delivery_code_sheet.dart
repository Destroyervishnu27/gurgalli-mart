import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../providers.dart';

/// Asks for the 4-digit code the buyer reads out and completes the
/// delivery with it. The code is checked on the server; the app never
/// knows it. Returns true once the delivery is done.
Future<bool> showDeliveryCodeSheet(
  BuildContext context, {
  required DeliveryModel delivery,
}) async {
  final delivered = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (context) => _DeliveryCodeSheet(delivery: delivery),
  );
  return delivered ?? false;
}

class _DeliveryCodeSheet extends ConsumerStatefulWidget {
  const _DeliveryCodeSheet({required this.delivery});

  final DeliveryModel delivery;

  @override
  ConsumerState<_DeliveryCodeSheet> createState() => _DeliveryCodeSheetState();
}

class _DeliveryCodeSheetState extends ConsumerState<_DeliveryCodeSheet> {
  String _code = '';
  bool _confirming = false;
  String? _error;

  Future<void> _confirm() async {
    if (_code.length != 4 || _confirming) return;
    setState(() {
      _confirming = true;
      _error = null;
    });
    try {
      await ref
          .read(deliveryServiceProvider)
          .deliver(widget.delivery.id, code: _code);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _confirming = false;
        _error = deliveryErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.xl,
        right: AppSpacing.xl,
        top: AppSpacing.xl,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Enter the delivery code', style: textTheme.titleLarge),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Ask the customer for the 4-digit code shown on their order, '
            'after collecting '
            '${formatPrice(widget.delivery.cashToCollect)} in cash.',
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          OtpInput(
            length: 4,
            enabled: !_confirming,
            onChanged: (code) => setState(() {
              _code = code;
              _error = null;
            }),
            onCompleted: (_) => _confirm(),
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              _error!,
              style: textTheme.bodySmall?.copyWith(color: AppColors.error),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: 'Confirm Delivery',
            expand: true,
            isLoading: _confirming,
            onPressed: _code.length == 4 ? _confirm : null,
          ),
        ],
      ),
    );
  }
}
