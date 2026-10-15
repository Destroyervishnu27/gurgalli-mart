import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../catalogue/catalogue_providers.dart';
import '../../catalogue/product_tile.dart';
import '../../router.dart';

/// Category & Sub-category Listing (Requirements doc, wireframe 6): the
/// DMart Ready layout, with a left-hand rail of categories and the chosen
/// category's sub-categories and products beside it.
class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key, this.categoryId});

  /// The category to open on, when arriving from a Home category tile.
  final String? categoryId;

  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen> {
  late String? _categoryId = widget.categoryId;
  String? _subCategoryId;

  @override
  void didUpdateWidget(CategoriesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final requested = widget.categoryId;
    if (requested != null && requested != oldWidget.categoryId) {
      _selectCategory(requested);
    }
  }

  void _selectCategory(String categoryId) {
    if (categoryId == _categoryId) return;
    setState(() {
      _categoryId = categoryId;
      _subCategoryId = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(topCategoriesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Categories')),
      body: categories.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const CatalogueMessage(
          icon: Icons.cloud_off_outlined,
          text: 'We could not load the categories.',
        ),
        data: (categories) {
          if (categories.isEmpty) {
            return const CatalogueMessage(
              icon: Icons.grid_view_outlined,
              text: 'No categories yet.',
            );
          }
          final selected = categories.firstWhere(
            (category) => category.id == _categoryId,
            orElse: () => categories.first,
          );
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 92,
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                  children: [
                    for (final category in categories)
                      CategoryTile(
                        category: category,
                        selected: category.id == selected.id,
                        onTap: () => _selectCategory(category.id),
                      ),
                  ],
                ),
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: _CategoryProducts(
                  key: ValueKey(selected.id),
                  category: selected,
                  subCategoryId: _subCategoryId,
                  onSubCategorySelected: (id) =>
                      setState(() => _subCategoryId = id),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The right-hand side: sub-category chips, then that sub-category's
/// products.
class _CategoryProducts extends ConsumerWidget {
  const _CategoryProducts({
    super.key,
    required this.category,
    required this.subCategoryId,
    required this.onSubCategorySelected,
  });

  final CategoryModel category;
  final String? subCategoryId;
  final ValueChanged<String> onSubCategorySelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subCategories = ref.watch(subCategoriesProvider(category.id));

    return subCategories.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => const CatalogueMessage(
        icon: Icons.cloud_off_outlined,
        text: 'We could not load this category.',
      ),
      data: (subCategories) {
        if (subCategories.isEmpty) {
          return CatalogueMessage(
            icon: Icons.inventory_2_outlined,
            text: 'Nothing in ${category.name} yet.',
          );
        }
        final selected = subCategories.firstWhere(
          (sub) => sub.id == subCategoryId,
          orElse: () => subCategories.first,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 52,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.sm,
                ),
                itemCount: subCategories.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: AppSpacing.sm),
                itemBuilder: (context, index) {
                  final sub = subCategories[index];
                  return ChoiceChip(
                    label: Text(sub.name),
                    selected: sub.id == selected.id,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => onSubCategorySelected(sub.id),
                  );
                },
              ),
            ),
            Expanded(child: _SubCategoryProducts(subCategory: selected)),
          ],
        );
      },
    );
  }
}

class _SubCategoryProducts extends ConsumerWidget {
  const _SubCategoryProducts({required this.subCategory});

  final CategoryModel subCategory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products = ref.watch(productsBySubCategoryProvider(subCategory.id));

    return products.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => const CatalogueMessage(
        icon: Icons.cloud_off_outlined,
        text: 'We could not load these products.',
      ),
      data: (products) {
        if (products.isEmpty) {
          return CatalogueMessage(
            icon: Icons.inventory_2_outlined,
            text: 'Nothing in ${subCategory.name} yet.',
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ProductGrid(
                products: products,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.sm,
                  0,
                  AppSpacing.sm,
                  AppSpacing.sm,
                ),
              ),
            ),
            TextButton(
              onPressed: () => context.push(
                Routes.subCategory(subCategory.id, subCategory.name),
              ),
              child: Text('Filter and sort ${subCategory.name}'),
            ),
          ],
        );
      },
    );
  }
}
