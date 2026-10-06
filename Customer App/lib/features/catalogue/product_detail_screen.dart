import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:theMart_shared/the_mart_shared.dart';

import '../../cart/cart_controller.dart';
import '../../catalogue/catalogue_providers.dart';
import '../../catalogue/price_cache.dart';
import '../../catalogue/product_tile.dart';
import '../../router.dart';

/// Product Detail (Requirements doc, wireframe 8). The price shown is the
/// two numbers the server resolved for this shopper: the final price, and
/// the MRP struck through.
class ProductDetailScreen extends ConsumerWidget {
  const ProductDetailScreen({super.key, required this.productId});

  final String productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final product = ref.watch(productProvider(productId));

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(title: const Text('Product Details')),
      body: product.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const CatalogueMessage(
          icon: Icons.cloud_off_outlined,
          text: 'We could not load this product.',
        ),
        data: (product) => product == null
            ? const CatalogueMessage(
                icon: Icons.search_off,
                text: 'This product is no longer available.',
              )
            : _ProductDetails(product: product),
      ),
      bottomNavigationBar: product.value == null
          ? null
          : _CartBar(product: product.value!),
    );
  }
}

class _ProductDetails extends ConsumerWidget {
  const _ProductDetails({required this.product});

  final ProductModel product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.read(pricesProvider.notifier).ensure([product.id]);
    final price = ref.watch(
      pricesProvider.select((prices) => prices[product.id]),
    );
    final textTheme = Theme.of(context).textTheme;
    final images = product.images.isEmpty ? <String?>[null] : product.images;

    return ListView(
      children: [
        SizedBox(
          height: 300,
          child: PageView(
            children: [for (final url in images) AppImage(url: url)],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(product.name, style: textTheme.titleLarge),
              if (product.packSize != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(product.packSize!, style: textTheme.bodyMedium),
              ],
              const SizedBox(height: AppSpacing.md),
              if (price == null)
                const SizedBox(
                  height: 28,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              else ...[
                PriceTag(price: price, large: true),
                const SizedBox(height: AppSpacing.xs),
                Text('Inclusive of all taxes', style: textTheme.bodySmall),
              ],
              const SizedBox(height: AppSpacing.md),
              _InfoChip(
                icon: product.inStock
                    ? Icons.bolt_outlined
                    : Icons.remove_shopping_cart_outlined,
                text: product.inStock
                    ? 'Delivery in 10–30 minutes'
                    : 'Out of stock',
              ),
              if (product.description.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xl),
                Text('About this product', style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                Text(product.description, style: textTheme.bodyMedium),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs + 2,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppColors.textPrimary),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        ],
      ),
    );
  }
}

/// The bottom bar: "Add to Cart" with the price, or the quantity in the cart
/// once the product is there.
class _CartBar extends ConsumerWidget {
  const _CartBar({required this.product});

  final ProductModel product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final price = ref.watch(
      pricesProvider.select((prices) => prices[product.id]),
    );
    final quantity = ref.watch(
      cartProvider.select((cart) => cart.quantityOf(product.id)),
    );
    void setQuantity(int value) =>
        changeCartQuantity(context, ref, product.id, value);

    final Widget child;
    if (!product.inStock) {
      child = const AppButton(
        label: 'Out of stock',
        expand: true,
        onPressed: null,
      );
    } else if (quantity <= 0) {
      child = AppButton(
        label: price == null
            ? 'Add to Cart'
            : 'Add to Cart — ${formatPrice(price.finalPrice)}',
        expand: true,
        onPressed: price == null ? null : () => setQuantity(1),
      );
    } else {
      child = Row(
        children: [
          IconButton.outlined(
            icon: const Icon(Icons.remove),
            tooltip: 'Decrease quantity',
            onPressed: () => setQuantity(quantity - 1),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Text(
              '$quantity in cart',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          IconButton.outlined(
            icon: const Icon(Icons.add),
            tooltip: 'Increase quantity',
            onPressed: () => setQuantity(quantity + 1),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: AppButton(
              label: 'View Cart',
              onPressed: () => context.go(Routes.cart),
            ),
          ),
        ],
      );
    }

    return SafeArea(minimum: const EdgeInsets.all(AppSpacing.lg), child: child);
  }
}
