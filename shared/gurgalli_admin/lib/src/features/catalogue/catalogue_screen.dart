import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../providers.dart';
import '../../router.dart';
import '../../widgets/admin_page.dart';

/// How the admin's retail discount reads in a table: "15%" or "₹20".
String discountLabelFor(ProductPricingModel pricing) {
  if (pricing.discountValue <= 0) return 'None';
  return pricing.discountType == DiscountType.percent
      ? '${_trim(pricing.discountValue)}%'
      : formatPrice(pricing.discountValue);
}

String _trim(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toString();

/// Catalogue (Requirements doc, Admin wireframe 4): every product with
/// what was entered for both kinds of buyer, side by side. The prices
/// shown are the admin's own entries; what a buyer pays is worked out by
/// the server from them.
class CatalogueScreen extends ConsumerStatefulWidget {
  const CatalogueScreen({super.key});

  @override
  ConsumerState<CatalogueScreen> createState() => _CatalogueScreenState();
}

class _CatalogueScreenState extends ConsumerState<CatalogueScreen> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final categories =
        ref.watch(categoriesProvider).value ?? const <CategoryModel>[];
    final categoryNames = {
      for (final category in categories) category.id: category.name,
    };

    return AdminPage(
      title: 'Catalogue',
      actions: [
        FilledButton.icon(
          onPressed: () => context.go(Routes.newProduct),
          icon: const Icon(Icons.add),
          label: const Text('Add Product'),
        ),
      ],
      children: [
        TextField(
          onChanged: (value) => setState(() => _search = value.toLowerCase()),
          decoration: const InputDecoration(
            hintText: 'Search products',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        AsyncPanel<List<ProductModel>>(
          value: ref.watch(productsProvider),
          builder: (products) => Panel(
            child: AdminTable(
              columns: const [
                'Product',
                'Category',
                'MRP',
                'Retail discount',
                'Wholesale price',
                'Min. qty',
                'Stock',
              ],
              empty: 'No products yet. Add the first one.',
              rows: [
                for (final product in products)
                  if (product.name.toLowerCase().contains(_search))
                    _row(context, product, categoryNames),
              ],
            ),
          ),
        ),
      ],
    );
  }

  DataRow _row(
    BuildContext context,
    ProductModel product,
    Map<String, String> categoryNames,
  ) {
    final pricing = ref.watch(pricingProvider(product.id)).value;
    String entered(String Function(ProductPricingModel pricing) read) =>
        pricing == null ? '—' : read(pricing);

    return DataRow(
      onSelectChanged: (_) => context.go(Routes.editProduct(product.id)),
      cells: [
        DataCell(
          Text(
            (product.packSize ?? '').isEmpty
                ? product.name
                : '${product.name} (${product.packSize})',
          ),
        ),
        DataCell(Text(categoryNames[product.category] ?? '—')),
        DataCell(Text(entered((p) => formatPrice(p.mrp)))),
        DataCell(Text(entered(discountLabelFor))),
        DataCell(Text(entered((p) => formatPrice(p.wholesalePrice)))),
        DataCell(
          Text(
            entered(
              (p) => p.wholesaleMinQty > 0 ? '${p.wholesaleMinQty}' : 'None',
            ),
          ),
        ),
        DataCell(Text('${product.stock}')),
      ],
    );
  }
}
