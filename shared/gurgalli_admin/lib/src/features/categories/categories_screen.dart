import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../providers.dart';
import '../../widgets/admin_page.dart';

/// Category & Sub-category Management (Requirements doc, Admin wireframe
/// 5). This is the structure shoppers browse by in both buyer apps.
class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key});

  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen> {
  /// The top-level category whose sub-categories are shown.
  String? _selectedId;

  Future<String?> _askName(String title, {String initial = ''}) {
    final controller = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 360,
          child: TextField(
            controller: controller,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            onSubmitted: (value) => Navigator.of(context).pop(value.trim()),
            decoration: const InputDecoration(labelText: 'Name'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _add({String? parentId}) async {
    final name = await _askName(
      parentId == null ? 'New category' : 'New sub-category',
    );
    if (name == null || name.isEmpty) return;
    try {
      await ref.read(categoryRepositoryProvider).add(name, parentId: parentId);
    } catch (_) {
      showMessage(ref, 'We could not add that. Please try again.');
    }
  }

  Future<void> _rename(CategoryModel category) async {
    final name = await _askName('Rename', initial: category.name);
    if (name == null || name.isEmpty || name == category.name) return;
    try {
      await ref.read(categoryRepositoryProvider).rename(category.id, name);
    } catch (_) {
      showMessage(ref, 'We could not rename that. Please try again.');
    }
  }

  /// A category in use cannot be deleted: its products and sub-categories
  /// would be left pointing at nothing.
  Future<void> _delete(
    CategoryModel category,
    List<CategoryModel> all,
    List<ProductModel> products,
  ) async {
    final children = all.where((c) => c.parentId == category.id).length;
    final used = products
        .where((p) => p.category == category.id || p.subCategory == category.id)
        .length;
    if (children > 0 || used > 0) {
      showMessage(
        ref,
        children > 0
            ? '${category.name} still has $children '
                  '${children == 1 ? 'sub-category' : 'sub-categories'}. '
                  'Delete those first.'
            : '${category.name} still has $used '
                  '${used == 1 ? 'product' : 'products'}. Move those first.',
      );
      return;
    }
    final agreed = await confirm(
      context,
      title: 'Delete ${category.name}?',
      message: 'It will no longer appear in the apps.',
      confirmLabel: 'Delete',
    );
    if (!agreed) return;
    try {
      await ref.read(categoryRepositoryProvider).delete(category.id);
      if (_selectedId == category.id) setState(() => _selectedId = null);
    } catch (_) {
      showMessage(ref, 'We could not delete that. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final products =
        ref.watch(productsProvider).value ?? const <ProductModel>[];

    return AdminPage(
      title: 'Categories',
      actions: [
        FilledButton.icon(
          onPressed: _add,
          icon: const Icon(Icons.add),
          label: const Text('Add Category'),
        ),
      ],
      children: [
        AsyncPanel<List<CategoryModel>>(
          value: ref.watch(categoriesProvider),
          builder: (all) {
            final topLevel = all.where((c) => c.isTopLevel).toList();
            final selected = topLevel
                .where((c) => c.id == _selectedId)
                .firstOrNull;
            final children = selected == null
                ? const <CategoryModel>[]
                : all.where((c) => c.parentId == selected.id).toList();

            Widget tile(CategoryModel category, {bool selectable = false}) {
              final count = products
                  .where(
                    (p) =>
                        p.category == category.id ||
                        p.subCategory == category.id,
                  )
                  .length;
              return ListTile(
                selected: selectable && category.id == _selectedId,
                selectedTileColor: AppColors.primaryLight,
                title: Text(category.name),
                subtitle: Text(count == 1 ? '1 product' : '$count products'),
                onTap: selectable
                    ? () => setState(() => _selectedId = category.id)
                    : null,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit_outlined),
                      tooltip: 'Rename ${category.name}',
                      onPressed: () => _rename(category),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: 'Delete ${category.name}',
                      onPressed: () => _delete(category, all, products),
                    ),
                  ],
                ),
              );
            }

            final categoriesPanel = Panel(
              title: 'Categories',
              child: topLevel.isEmpty
                  ? const Text('No categories yet. Add the first one.')
                  : Column(
                      children: [
                        for (final category in topLevel)
                          tile(category, selectable: true),
                      ],
                    ),
            );
            final subPanel = Panel(
              title: selected == null
                  ? 'Sub-categories'
                  : 'Sub-categories of ${selected.name}',
              child: selected == null
                  ? const Text('Choose a category to see its sub-categories.')
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (children.isEmpty)
                          const Text('No sub-categories yet.'),
                        for (final category in children) tile(category),
                        const SizedBox(height: AppSpacing.md),
                        OutlinedButton.icon(
                          onPressed: () => _add(parentId: selected.id),
                          icon: const Icon(Icons.add),
                          label: const Text('Add Sub-category'),
                        ),
                      ],
                    ),
            );

            return LayoutBuilder(
              builder: (context, constraints) => constraints.maxWidth < 720
                  ? Column(
                      children: [
                        categoriesPanel,
                        const SizedBox(height: AppSpacing.lg),
                        subPanel,
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: categoriesPanel),
                        const SizedBox(width: AppSpacing.lg),
                        Expanded(child: subPanel),
                      ],
                    ),
            );
          },
        ),
      ],
    );
  }
}
