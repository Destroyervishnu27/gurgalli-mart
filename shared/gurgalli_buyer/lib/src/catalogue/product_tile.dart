import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../cart/cart_controller.dart';
import '../router.dart';
import 'price_cache.dart';

/// Tells the shopper when a cart change could not be saved.
Future<void> changeCartQuantity(
  BuildContext context,
  WidgetRef ref,
  String productId,
  int quantity,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await ref.read(cartProvider.notifier).setQuantity(productId, quantity);
  } catch (_) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('We could not update your cart. Please try again.'),
        ),
      );
  }
}

/// The shared [ProductCard], wired to this shopper's resolved price and
/// cart. Tapping it opens the product.
class ProductTile extends ConsumerWidget {
  const ProductTile({super.key, required this.product});

  final ProductModel product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final price = ref.watch(
      pricesProvider.select((prices) => prices[product.id]),
    );
    final quantity = ref.watch(
      cartProvider.select((cart) => cart.quantityOf(product.id)),
    );

    return ProductCard(
      product: product,
      price: price,
      quantity: quantity,
      onTap: () => context.push(Routes.product(product.id)),
      onQuantityChanged: (quantity) =>
          changeCartQuantity(context, ref, product.id, quantity),
    );
  }
}

/// A two-column grid of products that fetches their prices as they appear.
class ProductGrid extends ConsumerWidget {
  const ProductGrid({
    super.key,
    required this.products,
    this.padding = const EdgeInsets.all(AppSpacing.md),
  });

  final List<ProductModel> products;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.read(pricesProvider.notifier).ensure(products.map((p) => p.id));

    return GridView.builder(
      padding: padding,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisExtent: 290,
        crossAxisSpacing: AppSpacing.sm,
        mainAxisSpacing: AppSpacing.sm,
      ),
      itemCount: products.length,
      itemBuilder: (context, index) => ProductTile(product: products[index]),
    );
  }
}

/// Centred message for an empty or failed list.
class CatalogueMessage extends StatelessWidget {
  const CatalogueMessage({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: AppColors.textSecondary),
            const SizedBox(height: AppSpacing.md),
            Text(
              text,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
