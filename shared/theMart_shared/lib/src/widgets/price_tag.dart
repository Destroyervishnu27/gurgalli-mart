import 'package:flutter/material.dart';

import '../models/resolved_price.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../utils/price_formatter.dart';

/// The price as every shopper sees it: the final price, the MRP struck
/// through beside it, and a discount badge.
///
/// Takes a [ResolvedPrice] on purpose, so it can only show a price the
/// server resolved.
class PriceTag extends StatelessWidget {
  const PriceTag({
    super.key,
    required this.price,
    this.large = false,
    this.showDiscountBadge = true,
  });

  final ResolvedPrice price;

  /// Larger text, for the Product Detail screen.
  final bool large;
  final bool showDiscountBadge;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final finalStyle = (large ? textTheme.titleLarge : textTheme.titleMedium)
        ?.copyWith(fontWeight: FontWeight.w700, color: AppColors.textPrimary);
    final mrpStyle = (large ? textTheme.bodyMedium : textTheme.bodySmall)
        ?.copyWith(
          color: AppColors.textSecondary,
          decoration: TextDecoration.lineThrough,
        );
    final badge = showDiscountBadge
        ? discountLabel(mrp: price.mrp, finalPrice: price.finalPrice)
        : null;

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      children: [
        Text(formatPrice(price.finalPrice), style: finalStyle),
        if (price.hasDiscount) Text(formatPrice(price.mrp), style: mrpStyle),
        if (badge != null)
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xs + 2,
              vertical: 2,
            ),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppSpacing.xs),
            ),
            child: Text(
              badge,
              style: textTheme.labelSmall?.copyWith(
                color: AppColors.success,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }
}
