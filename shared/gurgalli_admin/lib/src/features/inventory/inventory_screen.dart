import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../providers.dart';
import '../../widgets/admin_page.dart';

/// Inventory Management (Requirements doc, Admin wireframe 7): what is on
/// the shelf, and what needs reordering. Stock goes down by itself as
/// orders are confirmed and back up when one is cancelled.
class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key});

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  bool _needsAttentionOnly = false;

  Future<void> _edit(ProductModel product) async {
    final stock = TextEditingController(text: '${product.stock}');
    final reorder = TextEditingController(text: '${product.reorderLevel}');
    final digits = [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(6),
    ];
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(product.name),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: stock,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: digits,
                decoration: const InputDecoration(labelText: 'Stock'),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: reorder,
                keyboardType: TextInputType.number,
                inputFormatters: digits,
                decoration: const InputDecoration(
                  labelText: 'Reorder Level',
                  helperText: 'Alert at this stock; 0 for none',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved != true) return;
    try {
      await ref
          .read(productRepositoryProvider)
          .setStock(
            product.id,
            stock: int.tryParse(stock.text) ?? 0,
            reorderLevel: int.tryParse(reorder.text) ?? 0,
          );
      showMessage(ref, 'Stock updated for ${product.name}.');
    } catch (_) {
      showMessage(ref, 'We could not update the stock. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AdminPage(
      title: 'Inventory',
      children: [
        FilterChip(
          label: const Text('Low or out of stock only'),
          selected: _needsAttentionOnly,
          onSelected: (value) => setState(() => _needsAttentionOnly = value),
        ),
        const SizedBox(height: AppSpacing.lg),
        AsyncPanel<List<ProductModel>>(
          value: ref.watch(productsProvider),
          builder: (products) => Panel(
            child: AdminTable(
              columns: const [
                'Product',
                'Stock',
                'Reorder level',
                'Status',
                '',
              ],
              empty: _needsAttentionOnly
                  ? 'Nothing is low or out of stock.'
                  : 'No products yet.',
              rows: [
                for (final product in products)
                  if (!_needsAttentionOnly ||
                      !product.inStock ||
                      product.isLowStock)
                    DataRow(
                      cells: [
                        DataCell(
                          Text(
                            (product.packSize ?? '').isEmpty
                                ? product.name
                                : '${product.name} (${product.packSize})',
                          ),
                        ),
                        DataCell(Text('${product.stock}')),
                        DataCell(
                          Text(
                            product.reorderLevel > 0
                                ? '${product.reorderLevel}'
                                : 'None',
                          ),
                        ),
                        DataCell(
                          !product.inStock
                              ? const StatusChip(
                                  'Out of stock',
                                  color: AppColors.error,
                                )
                              : product.isLowStock
                              ? const StatusChip('Low', color: AppColors.accent)
                              : const StatusChip(
                                  'In stock',
                                  color: AppColors.success,
                                ),
                        ),
                        DataCell(
                          TextButton(
                            onPressed: () => _edit(product),
                            child: const Text('Update'),
                          ),
                        ),
                      ],
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
