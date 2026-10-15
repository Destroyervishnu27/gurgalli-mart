import 'package:flutter/material.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

/// The itemised bill card: item total, fees, and the amount to pay.
class BillSummary extends StatelessWidget {
  const BillSummary({
    super.key,
    required this.itemTotal,
    required this.deliveryFee,
    required this.handlingFee,
    required this.toPay,
    this.discount = 0,
    this.couponCode,
    this.totalLabel = 'To Pay',
    this.showDeliveryFee = true,
  });

  final double itemTotal;
  final double deliveryFee;
  final double handlingFee;
  final double toPay;

  /// What a coupon took off; the line is hidden when this is zero.
  final double discount;
  final String? couponCode;
  final String totalLabel;

  /// False for a Pickup Point order, which has no delivery fee line at all.
  final bool showDeliveryFee;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: [
          Expanded(child: Text(label, style: textTheme.bodyMedium)),
          Text(value, style: textTheme.bodyMedium),
        ],
      ),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          children: [
            row('Item total', formatPrice(itemTotal)),
            if (discount > 0)
              row(
                couponCode == null ? 'Coupon' : 'Coupon $couponCode',
                '−${formatPrice(discount)}',
              ),
            if (showDeliveryFee)
              row(
                'Delivery fee',
                deliveryFee > 0 ? formatPrice(deliveryFee) : 'FREE',
              ),
            if (handlingFee > 0) row('Handling fee', formatPrice(handlingFee)),
            const Divider(),
            Row(
              children: [
                Expanded(child: Text(totalLabel, style: textTheme.titleMedium)),
                Text(formatPrice(toPay), style: textTheme.titleMedium),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
