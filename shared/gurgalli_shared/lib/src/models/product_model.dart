import 'model_utils.dart';

/// A catalogue product: `products/{id}`.
///
/// It carries no price. A buyer app gets the price from
/// `PriceResolverService` as a `ResolvedPrice`; the pricing the admin
/// enters is a separate, admin-only `ProductPricingModel`.
class ProductModel {
  const ProductModel({
    required this.id,
    required this.name,
    this.description = '',
    this.images = const [],
    required this.category,
    this.subCategory,
    this.packSize,
    this.stock = 0,
    this.reorderLevel = 0,
    this.isFeatured = false,
  });

  factory ProductModel.fromMap(String id, Map<String, dynamic> map) =>
      ProductModel(
        id: id,
        name: map['name'] as String? ?? '',
        description: map['description'] as String? ?? '',
        images: toStringList(map['images']),
        category: map['category'] as String? ?? '',
        subCategory: map['subCategory'] as String?,
        packSize: map['packSize'] as String?,
        stock: toInt(map['stock']),
        reorderLevel: toInt(map['reorderLevel']),
        isFeatured: map['isFeatured'] as bool? ?? false,
      );

  final String id;
  final String name;
  final String description;
  final List<String> images;

  /// Category document id.
  final String category;

  /// Sub-category document id, if the product sits under one.
  final String? subCategory;

  /// e.g. "1 kg", "500 ml", "Pack of 6".
  final String? packSize;

  final int stock;

  /// The stock level at or below which the admin wants to reorder; 0
  /// means no alert.
  final int reorderLevel;

  /// Picked by the admin to appear under "Best Deals" on the Home screen.
  final bool isFeatured;

  bool get inStock => stock > 0;

  /// In stock, but down to the reorder level.
  bool get isLowStock => stock > 0 && stock <= reorderLevel;

  String? get primaryImage => images.isEmpty ? null : images.first;

  Map<String, dynamic> toMap() => {
    'name': name,
    'description': description,
    'images': images,
    'category': category,
    'subCategory': subCategory,
    'packSize': packSize,
    'stock': stock,
    'reorderLevel': reorderLevel,
    'isFeatured': isFeatured,
  };
}
