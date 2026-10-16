import 'package:flutter/material.dart';

import '../models/product_model.dart';
import '../models/resolved_price.dart';
import '../theme/brand_colors.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'app_button.dart';
import 'app_image.dart';
import 'price_tag.dart';

/// Instamart-style product card for grids and carousels: image, name, pack
/// size, price, and an ADD button that becomes a quantity stepper.
///
/// The same card is used by the Customer and Wholesaler apps. It needs a
/// bounded height (a grid cell or a `SizedBox`), since the image fills the
/// space the text leaves.
class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    required this.price,
    this.quantity = 0,
    this.onTap,
    this.onQuantityChanged,
  });

  final ProductModel product;

  /// The server-resolved price; null while it is still loading.
  final ResolvedPrice? price;

  /// How many of this product are in the cart.
  final int quantity;
  final VoidCallback? onTap;

  /// Called with the new cart quantity. The first add jumps straight to the
  /// minimum order quantity, and stepping below it removes the item.
  final ValueChanged<int>? onQuantityChanged;

  int get _minQty {
    final minQty = price?.minQty ?? 1;
    return minQty < 1 ? 1 : minQty;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final price = this.price;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: AppImage(url: product.primaryImage)),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall,
                  ),
                  if (product.packSize != null)
                    Text(product.packSize!, style: textTheme.bodySmall),
                  const SizedBox(height: AppSpacing.xs),
                  if (price == null)
                    const _PricePlaceholder()
                  else
                    PriceTag(price: price),
                  if (_minQty > 1)
                    Text('Min. qty $_minQty', style: textTheme.labelSmall),
                  const SizedBox(height: AppSpacing.sm),
                  _buildAction(textTheme),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAction(TextTheme textTheme) {
    if (!product.inStock) {
      return Text(
        'Out of stock',
        style: textTheme.labelLarge?.copyWith(color: AppColors.textSecondary),
      );
    }
    final onQuantityChanged = price == null ? null : this.onQuantityChanged;
    if (quantity <= 0) {
      return AppButton(
        label: 'ADD',
        variant: AppButtonVariant.secondary,
        expand: true,
        onPressed: onQuantityChanged == null
            ? null
            : () => onQuantityChanged(_minQty),
      );
    }
    return _QuantityStepper(
      quantity: quantity,
      onDecrement: onQuantityChanged == null
          ? null
          : () => onQuantityChanged(quantity - 1 < _minQty ? 0 : quantity - 1),
      onIncrement: onQuantityChanged == null
          ? null
          : () => onQuantityChanged(quantity + 1),
    );
  }
}

class _PricePlaceholder extends StatelessWidget {
  const _PricePlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 72,
      height: 18,
      decoration: BoxDecoration(
        color: AppColors.border,
        borderRadius: BorderRadius.circular(AppSpacing.xs),
      ),
    );
  }
}

class _QuantityStepper extends StatelessWidget {
  const _QuantityStepper({
    required this.quantity,
    required this.onDecrement,
    required this.onIncrement,
  });

  final int quantity;
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.brand.primary,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _StepButton(
            icon: Icons.remove,
            tooltip: 'Decrease quantity',
            onPressed: onDecrement,
          ),
          Text(
            '$quantity',
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(color: AppColors.textOnPrimary),
          ),
          _StepButton(
            icon: Icons.add,
            tooltip: 'Increase quantity',
            onPressed: onIncrement,
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon, size: 18),
      tooltip: tooltip,
      color: AppColors.textOnPrimary,
      visualDensity: VisualDensity.compact,
      onPressed: onPressed,
    );
  }
}
