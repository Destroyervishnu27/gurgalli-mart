import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../providers.dart';
import '../../router.dart';
import '../../widgets/admin_page.dart';

/// Catalogue images may be up to this size; the storage rules agree.
const maxImageBytes = 5 * 1024 * 1024;

/// Add / Edit Product (Requirements doc, Admin wireframe 3): the screen
/// where the admin sets what each kind of buyer pays.
///
/// The pricing model here is the one the business owner confirmed: one MRP,
/// a retail discount off it, and a wholesale price with an optional minimum
/// quantity. The form only records what is entered. The price a buyer sees
/// is worked out by the server.
class ProductFormScreen extends ConsumerWidget {
  const ProductFormScreen({super.key, this.productId});

  /// Null to add a product.
  final String? productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = productId;
    if (id == null) return const _ProductForm();

    final products = ref.watch(productsProvider);
    final pricing = ref.watch(pricingProvider(id));
    if (products.isLoading || pricing.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    final product = products.value?.where((p) => p.id == id).firstOrNull;
    if (product == null) {
      return const AdminPage(
        title: 'Edit Product',
        children: [Text('This product no longer exists.')],
      );
    }
    return _ProductForm(
      key: ValueKey(id),
      product: product,
      pricing: pricing.value,
    );
  }
}

class _ProductForm extends ConsumerStatefulWidget {
  const _ProductForm({super.key, this.product, this.pricing});

  final ProductModel? product;
  final ProductPricingModel? pricing;

  @override
  ConsumerState<_ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends ConsumerState<_ProductForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.product?.name);
  late final _description = TextEditingController(
    text: widget.product?.description,
  );
  late final _packSize = TextEditingController(text: widget.product?.packSize);
  late final _stock = TextEditingController(
    text: '${widget.product?.stock ?? 0}',
  );
  late final _reorderLevel = TextEditingController(
    text: '${widget.product?.reorderLevel ?? 0}',
  );
  late final _purchasePrice = _money(widget.pricing?.purchasePrice);
  late final _mrp = _money(widget.pricing?.mrp);
  late final _discountValue = _money(widget.pricing?.discountValue);
  late final _wholesalePrice = _money(widget.pricing?.wholesalePrice);
  late final _wholesaleMinQty = TextEditingController(
    text: '${widget.pricing?.wholesaleMinQty ?? 0}',
  );

  late String? _category = widget.product?.category;
  late String? _subCategory = widget.product?.subCategory;
  late DiscountType _discountType =
      widget.pricing?.discountType ?? DiscountType.percent;
  late bool _featured = widget.product?.isFeatured ?? false;
  late final List<String> _images = [...?widget.product?.images];

  /// New products get their id up front, so images can be stored under it.
  late final String _id =
      widget.product?.id ?? ref.read(productRepositoryProvider).newId();

  bool _saving = false;
  bool _uploading = false;
  String? _error;

  static TextEditingController _money(double? value) => TextEditingController(
    text: value == null || value == 0
        ? ''
        : (value == value.roundToDouble()
              ? value.toStringAsFixed(0)
              : value.toString()),
  );

  @override
  void dispose() {
    for (final controller in [
      _name,
      _description,
      _packSize,
      _stock,
      _reorderLevel,
      _purchasePrice,
      _mrp,
      _discountValue,
      _wholesalePrice,
      _wholesaleMinQty,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  static double _number(TextEditingController controller) =>
      double.tryParse(controller.text.trim()) ?? 0;

  static String? _required(String? value) =>
      (value ?? '').trim().isEmpty ? 'Required' : null;

  String? _validMrp(String? value) =>
      _number(_mrp) > 0 ? null : 'Enter the MRP';

  String? _validDiscount(String? value) {
    final discount = _number(_discountValue);
    if (discount < 0) return 'Cannot be negative';
    if (_discountType == DiscountType.percent && discount > 100) {
      return 'A percentage cannot be over 100';
    }
    if (_discountType == DiscountType.fixed && discount > _number(_mrp)) {
      return 'Cannot be more than the MRP';
    }
    return null;
  }

  String? _validWholesale(String? value) {
    final price = _number(_wholesalePrice);
    if (price <= 0) return 'Enter the wholesale price';
    if (price > _number(_mrp)) return 'Cannot be more than the MRP';
    return null;
  }

  Future<void> _addImage() async {
    final picked = await ref.read(documentPickerProvider)();
    if (picked == null || !mounted) return;
    if (!picked.contentType.startsWith('image/')) {
      setState(() => _error = 'Choose a photo: JPG, PNG, or WebP.');
      return;
    }
    if (picked.bytes.length > maxImageBytes) {
      setState(() => _error = 'That image is too large. The limit is 5 MB.');
      return;
    }
    setState(() {
      _uploading = true;
      _error = null;
    });
    try {
      final url = await ref
          .read(storageServiceProvider)
          .uploadBytes(
            path: StorageService.productImagePath(
              _id,
              '${_images.length + 1}-${picked.name}',
            ),
            bytes: picked.bytes,
            contentType: picked.contentType,
          );
      if (mounted) setState(() => _images.add(url));
    } catch (_) {
      if (mounted) setState(() => _error = 'We could not upload that image.');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final product = ProductModel(
      id: _id,
      name: _name.text.trim(),
      description: _description.text.trim(),
      images: _images,
      category: _category!,
      subCategory: _subCategory,
      packSize: _packSize.text.trim().isEmpty ? null : _packSize.text.trim(),
      stock: int.tryParse(_stock.text.trim()) ?? 0,
      reorderLevel: int.tryParse(_reorderLevel.text.trim()) ?? 0,
      isFeatured: _featured,
    );
    final pricing = ProductPricingModel(
      purchasePrice: _number(_purchasePrice),
      mrp: _number(_mrp),
      discountType: _discountType,
      discountValue: _number(_discountValue),
      wholesalePrice: _number(_wholesalePrice),
      wholesaleMinQty: int.tryParse(_wholesaleMinQty.text.trim()) ?? 0,
    );
    try {
      await ref.read(productRepositoryProvider).save(product, pricing);
      ref.invalidate(pricingProvider(_id));
      if (!mounted) return;
      showMessage(ref, '${product.name} saved.');
      context.go(Routes.catalogue);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'We could not save the product. Please try again.';
      });
    }
  }

  Future<void> _delete() async {
    final agreed = await confirm(
      context,
      title: 'Delete ${widget.product!.name}?',
      message:
          'It will disappear from both apps. Orders already placed keep '
          'their record of it.',
      confirmLabel: 'Delete',
    );
    if (!agreed) return;
    try {
      await ref.read(productRepositoryProvider).delete(_id);
      if (!mounted) return;
      showMessage(ref, 'Product deleted.');
      context.go(Routes.catalogue);
    } catch (_) {
      if (mounted) setState(() => _error = 'We could not delete the product.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories =
        ref.watch(categoriesProvider).value ?? const <CategoryModel>[];
    final topLevel = [
      for (final category in categories)
        if (category.isTopLevel) category,
    ];
    final subCategories = [
      for (final category in categories)
        if (category.parentId != null && category.parentId == _category)
          category,
    ];
    final textTheme = Theme.of(context).textTheme;
    final editing = widget.product != null;
    final money = [
      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
      LengthLimitingTextInputFormatter(9),
    ];
    final wholeNumber = [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(6),
    ];

    return Form(
      key: _formKey,
      child: AdminPage(
        title: editing ? 'Edit Product' : 'Add Product',
        actions: [
          if (editing)
            OutlinedButton(
              onPressed: _saving ? null : _delete,
              child: const Text('Delete'),
            ),
          OutlinedButton(
            onPressed: _saving ? null : () => context.go(Routes.catalogue),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: _saving || _uploading ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Save Product'),
          ),
        ],
        children: [
          if (_error != null) ...[
            Text(
              _error!,
              style: textTheme.bodyMedium?.copyWith(color: AppColors.error),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          Panel(
            title: 'Basic Details',
            child: Column(
              children: [
                TextFormField(
                  controller: _name,
                  validator: _required,
                  decoration: const InputDecoration(labelText: 'Product Name'),
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _description,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                const SizedBox(height: AppSpacing.md),
                _FieldRow(
                  children: [
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      key: const ValueKey('category'),
                      initialValue: topLevel.any((c) => c.id == _category)
                          ? _category
                          : null,
                      validator: (value) => value == null ? 'Required' : null,
                      decoration: const InputDecoration(labelText: 'Category'),
                      items: [
                        for (final category in topLevel)
                          DropdownMenuItem(
                            value: category.id,
                            child: Text(category.name),
                          ),
                      ],
                      onChanged: (value) => setState(() {
                        _category = value;
                        _subCategory = null;
                      }),
                    ),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      // Rebuilt for each category, whose list it shows.
                      key: ValueKey('sub-$_category'),
                      initialValue:
                          subCategories.any((c) => c.id == _subCategory)
                          ? _subCategory
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Sub-category',
                      ),
                      items: [
                        for (final category in subCategories)
                          DropdownMenuItem(
                            value: category.id,
                            child: Text(category.name),
                          ),
                      ],
                      onChanged: subCategories.isEmpty
                          ? null
                          : (value) => setState(() => _subCategory = value),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _FieldRow(
                  children: [
                    TextFormField(
                      controller: _packSize,
                      decoration: const InputDecoration(
                        labelText: 'Pack Size',
                        hintText: '1 kg, 500 ml, Pack of 6',
                      ),
                    ),
                    TextFormField(
                      controller: _stock,
                      keyboardType: TextInputType.number,
                      inputFormatters: wholeNumber,
                      decoration: const InputDecoration(labelText: 'Stock'),
                    ),
                    TextFormField(
                      controller: _reorderLevel,
                      keyboardType: TextInputType.number,
                      inputFormatters: wholeNumber,
                      decoration: const InputDecoration(
                        labelText: 'Reorder Level',
                        helperText: 'Alert at this stock; 0 for none',
                      ),
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Show under "Best Deals" on Home'),
                  value: _featured,
                  onChanged: (value) => setState(() => _featured = value),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final url in _images)
                        InputChip(
                          avatar: const Icon(Icons.image_outlined, size: 18),
                          label: Text('Image ${_images.indexOf(url) + 1}'),
                          onDeleted: () => setState(() => _images.remove(url)),
                        ),
                      OutlinedButton.icon(
                        onPressed: _uploading ? null : _addImage,
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                        label: Text(_uploading ? 'Uploading…' : 'Add Image'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Panel(
            title: 'Pricing — Retail Customer',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _FieldRow(
                  children: [
                    TextFormField(
                      controller: _mrp,
                      keyboardType: TextInputType.number,
                      inputFormatters: money,
                      validator: _validMrp,
                      decoration: const InputDecoration(labelText: 'MRP (₹)'),
                    ),
                    DropdownButtonFormField<DiscountType>(
                      isExpanded: true,
                      initialValue: _discountType,
                      decoration: const InputDecoration(
                        labelText: 'Discount Type',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: DiscountType.percent,
                          child: Text('Percent (%)'),
                        ),
                        DropdownMenuItem(
                          value: DiscountType.fixed,
                          child: Text('Fixed (₹)'),
                        ),
                      ],
                      onChanged: (value) =>
                          setState(() => _discountType = value!),
                    ),
                    TextFormField(
                      controller: _discountValue,
                      keyboardType: TextInputType.number,
                      inputFormatters: money,
                      validator: _validDiscount,
                      decoration: const InputDecoration(
                        labelText: 'Discount Value',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'A retail customer pays the MRP less this discount.',
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Panel(
            title: 'Pricing — Wholesaler',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _FieldRow(
                  children: [
                    TextFormField(
                      controller: _wholesalePrice,
                      keyboardType: TextInputType.number,
                      inputFormatters: money,
                      validator: _validWholesale,
                      decoration: const InputDecoration(
                        labelText: 'Wholesale Price (₹)',
                      ),
                    ),
                    TextFormField(
                      controller: _wholesaleMinQty,
                      keyboardType: TextInputType.number,
                      inputFormatters: wholeNumber,
                      decoration: const InputDecoration(
                        labelText: 'Minimum Order Quantity',
                        helperText: '0 for no minimum',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'An approved wholesaler pays this price per unit.',
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Panel(
            title: 'Your Cost',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _FieldRow(
                  children: [
                    TextFormField(
                      controller: _purchasePrice,
                      keyboardType: TextInputType.number,
                      inputFormatters: money,
                      decoration: const InputDecoration(
                        labelText: 'Purchase Price (₹)',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'What the business paid. Only admins ever see this; it '
                  'does not change what a buyer pays.',
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Fields side by side on a wide window, stacked on a narrow one.
class _FieldRow extends StatelessWidget {
  const _FieldRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 560) {
          return Column(
            children: [
              for (final (index, child) in children.indexed) ...[
                if (index > 0) const SizedBox(height: AppSpacing.md),
                child,
              ],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (index, child) in children.indexed) ...[
              if (index > 0) const SizedBox(width: AppSpacing.md),
              Expanded(child: child),
            ],
          ],
        );
      },
    );
  }
}
