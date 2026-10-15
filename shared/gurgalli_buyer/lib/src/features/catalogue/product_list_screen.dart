import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../catalogue/catalogue_providers.dart';
import '../../catalogue/price_cache.dart';
import '../../catalogue/product_tile.dart';

enum _SortOrder {
  name('Name'),
  priceLowToHigh('Price: low to high'),
  priceHighToLow('Price: high to low'),
  biggestDiscount('Biggest discount');

  const _SortOrder(this.label);

  final String label;
}

/// Product Listing Grid (Requirements doc, wireframe 7): a full-width grid
/// with Filter and Sort. Used for a sub-category and for Home's deals.
class ProductListScreen extends ConsumerStatefulWidget {
  const ProductListScreen.deals({super.key})
    : subCategoryId = null,
      title = 'Best Deals For You';

  const ProductListScreen.subCategory({
    super.key,
    required String this.subCategoryId,
    required this.title,
  });

  /// Null for the deals list.
  final String? subCategoryId;
  final String title;

  @override
  ConsumerState<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends ConsumerState<ProductListScreen> {
  _SortOrder _sort = _SortOrder.name;
  bool _inStockOnly = false;
  bool _onOfferOnly = false;

  /// Applies the filters and sort. Sorting by price or discount uses the
  /// server-resolved prices; a product whose price has not arrived yet goes
  /// last rather than being guessed at.
  List<ProductModel> _arrange(
    List<ProductModel> products,
    Map<String, ResolvedPrice> prices,
  ) {
    double discountOf(ResolvedPrice price) =>
        price.mrp <= 0 ? 0 : (price.mrp - price.finalPrice) / price.mrp;

    final visible = [
      for (final product in products)
        if ((!_inStockOnly || product.inStock) &&
            (!_onOfferOnly || (prices[product.id]?.hasDiscount ?? false)))
          product,
    ];

    int byPrice(
      ProductModel a,
      ProductModel b,
      int Function(ResolvedPrice a, ResolvedPrice b) compare,
    ) {
      final priceA = prices[a.id];
      final priceB = prices[b.id];
      if (priceA == null || priceB == null) {
        if (priceA == null && priceB == null) return a.name.compareTo(b.name);
        return priceA == null ? 1 : -1;
      }
      final result = compare(priceA, priceB);
      return result != 0 ? result : a.name.compareTo(b.name);
    }

    visible.sort(
      (a, b) => switch (_sort) {
        _SortOrder.name => a.name.compareTo(b.name),
        _SortOrder.priceLowToHigh => byPrice(
          a,
          b,
          (x, y) => x.finalPrice.compareTo(y.finalPrice),
        ),
        _SortOrder.priceHighToLow => byPrice(
          a,
          b,
          (x, y) => y.finalPrice.compareTo(x.finalPrice),
        ),
        _SortOrder.biggestDiscount => byPrice(
          a,
          b,
          (x, y) => discountOf(y).compareTo(discountOf(x)),
        ),
      },
    );
    return visible;
  }

  @override
  Widget build(BuildContext context) {
    final subCategoryId = widget.subCategoryId;
    final products = subCategoryId == null
        ? ref.watch(featuredProductsProvider)
        : ref.watch(productsBySubCategoryProvider(subCategoryId));
    final prices = ref.watch(pricesProvider);

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              0,
            ),
            child: Wrap(
              spacing: AppSpacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilterChip(
                  label: const Text('In stock'),
                  selected: _inStockOnly,
                  onSelected: (value) => setState(() => _inStockOnly = value),
                ),
                FilterChip(
                  label: const Text('On offer'),
                  selected: _onOfferOnly,
                  onSelected: (value) => setState(() => _onOfferOnly = value),
                ),
                PopupMenuButton<_SortOrder>(
                  initialValue: _sort,
                  onSelected: (value) => setState(() => _sort = value),
                  itemBuilder: (context) => [
                    for (final order in _SortOrder.values)
                      PopupMenuItem(value: order, child: Text(order.label)),
                  ],
                  child: Chip(
                    avatar: const Icon(Icons.sort, size: 18),
                    label: Text('Sort: ${_sort.label}'),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: products.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => const CatalogueMessage(
                icon: Icons.cloud_off_outlined,
                text: 'We could not load these products.',
              ),
              data: (products) {
                final arranged = _arrange(products, prices);
                if (arranged.isEmpty) {
                  return CatalogueMessage(
                    icon: Icons.inventory_2_outlined,
                    text: products.isEmpty
                        ? 'Nothing here yet.'
                        : 'No products match these filters.',
                  );
                }
                return ProductGrid(products: arranged);
              },
            ),
          ),
        ],
      ),
    );
  }
}
