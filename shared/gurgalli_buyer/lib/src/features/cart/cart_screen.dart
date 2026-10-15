import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../cart/cart_controller.dart';
import '../../catalogue/price_cache.dart';
import '../../catalogue/product_tile.dart';
import '../../checkout/bill_summary.dart';
import '../../checkout/checkout_controller.dart';
import '../../router.dart';

/// Cart (Requirements doc, wireframe 9): the items with their resolved
/// prices, a bill, and the way into checkout.
class CartScreen extends ConsumerWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final view = ref.watch(cartViewProvider);
    ref
        .read(pricesProvider.notifier)
        .ensure(cart.items.map((item) => item.productId));

    final count = cart.totalQuantity;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          count == 0
              ? 'Cart'
              : 'Cart ($count ${count == 1 ? 'item' : 'items'})',
        ),
      ),
      body: view.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CatalogueMessage(
                    icon: Icons.shopping_cart_outlined,
                    text: 'Your cart is empty.',
                  ),
                  AppButton(
                    label: 'Start shopping',
                    onPressed: () => context.go(Routes.home),
                  ),
                ],
              ),
            )
          : _CartContents(view: view),
    );
  }
}

class _CartContents extends ConsumerWidget {
  const _CartContents({required this.view});

  final CartView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings =
        ref.watch(checkoutSettingsProvider).value ?? const CheckoutSettings();
    final textTheme = Theme.of(context).textTheme;
    final hasProblem = view.lines.any((line) => line.problem != null);
    final coupon = ref.watch(checkoutChoiceProvider).coupon;
    final discount = coupon?.previewDiscount(view.itemTotal) ?? 0;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Chip(
            avatar: const Icon(Icons.bolt_outlined, size: 18),
            label: const Text('Delivery in 10–30 minutes'),
            visualDensity: VisualDensity.compact,
          ),
        ),
        for (final line in view.lines) ...[
          _CartLineTile(line: line),
          const Divider(height: 1),
        ],
        const SizedBox(height: AppSpacing.lg),
        // Home Delivery is assumed here; choosing Pickup Point at the next
        // step removes the delivery fee.
        _CouponRow(coupon: coupon, itemTotal: view.itemTotal),
        const SizedBox(height: AppSpacing.sm),
        BillSummary(
          itemTotal: view.itemTotal,
          discount: discount,
          couponCode: coupon?.code,
          deliveryFee: settings.deliveryFee,
          handlingFee: settings.handlingFee,
          toPay:
              view.itemTotal -
              discount +
              settings.deliveryFee +
              settings.handlingFee,
        ),
        if (hasProblem) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            'Remove or reduce the items marked above to continue.',
            style: textTheme.bodySmall?.copyWith(color: AppColors.error),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        AppButton(
          label: 'Proceed to Checkout',
          expand: true,
          onPressed: view.canCheckout
              ? () => context.push(Routes.fulfilment)
              : null,
        ),
      ],
    );
  }
}

class _CartLineTile extends ConsumerWidget {
  const _CartLineTile({required this.line});

  final CartLine line;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final product = line.product;
    final problem = line.problem;
    final total = line.total;
    final productId = line.item.productId;
    void setQuantity(int quantity) =>
        changeCartQuantity(context, ref, productId, quantity);
    // Going below the minimum order (1 for retail) takes the line out.
    final removesLine = line.item.qty <= (line.price?.minQty ?? 1);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            child: SizedBox.square(
              dimension: 56,
              child: AppImage(url: product?.primaryImage),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product?.name ?? (line.productLoaded ? 'Unavailable' : '…'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall,
                ),
                if (product?.packSize != null)
                  Text(product!.packSize!, style: textTheme.bodySmall),
                if (problem != null)
                  Text(
                    problem,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    IconButton.outlined(
                      icon: Icon(
                        removesLine ? Icons.delete_outline : Icons.remove,
                        size: 18,
                      ),
                      tooltip: removesLine
                          ? 'Remove from cart'
                          : 'Decrease quantity',
                      visualDensity: VisualDensity.compact,
                      onPressed: () =>
                          setQuantity(removesLine ? 0 : line.item.qty - 1),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                      ),
                      child: Text(
                        '${line.item.qty}',
                        style: textTheme.titleSmall,
                      ),
                    ),
                    IconButton.outlined(
                      icon: const Icon(Icons.add, size: 18),
                      tooltip: 'Increase quantity',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setQuantity(line.item.qty + 1),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            total == null ? '' : formatPrice(total),
            style: textTheme.titleSmall,
          ),
        ],
      ),
    );
  }
}

/// "Apply coupon", or the applied coupon with what it saves and a way to
/// remove it.
class _CouponRow extends ConsumerWidget {
  const _CouponRow({required this.coupon, required this.itemTotal});

  final CouponModel? coupon;
  final double itemTotal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final coupon = this.coupon;
    if (coupon == null) {
      return Card(
        child: ListTile(
          leading: const Icon(Icons.local_offer_outlined),
          title: const Text('Apply coupon'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(Routes.offers),
        ),
      );
    }
    final shortfall = coupon.minOrderValue - itemTotal;
    return Card(
      child: ListTile(
        leading: const Icon(Icons.local_offer, color: AppColors.success),
        title: Text('${coupon.code} applied'),
        subtitle: Text(
          shortfall > 0
              ? 'Add ${formatPrice(shortfall)} more to use this coupon'
              : coupon.description,
        ),
        trailing: TextButton(
          onPressed: () =>
              ref.read(checkoutChoiceProvider.notifier).applyCoupon(null),
          child: const Text('Remove'),
        ),
      ),
    );
  }
}
