import 'enums.dart';
import 'model_utils.dart';

/// A catalogue product, including both raw price blocks exactly as the admin
/// entered them.
///
/// The raw price fields exist for the Admin apps' product form. Buyer apps
/// must not render them or derive a price from them: the price a shopper
/// sees always comes from `PriceResolverService` as a `ResolvedPrice`.
class ProductModel {
  const ProductModel({
    required this.id,
    required this.name,
    this.description = '',
    this.images = const [],
    required this.category,
    this.subCategory,
    this.packSize,
    required this.mrp,
    required this.customerPrice,
    this.customerDiscountType = DiscountType.percent,
    this.customerDiscountValue = 0,
    required this.wholesaleMrp,
    required this.wholesalePrice,
    this.wholesaleDiscountType = DiscountType.percent,
    this.wholesaleDiscountValue = 0,
    this.wholesaleMinQty,
    this.stock = 0,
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
        mrp: toDouble(map['mrp']),
        customerPrice: toDouble(map['customerPrice']),
        customerDiscountType: enumByName(
          DiscountType.values,
          map['customerDiscountType'],
          DiscountType.percent,
        ),
        customerDiscountValue: toDouble(map['customerDiscountValue']),
        wholesaleMrp: toDouble(map['wholesaleMrp']),
        wholesalePrice: toDouble(map['wholesalePrice']),
        wholesaleDiscountType: enumByName(
          DiscountType.values,
          map['wholesaleDiscountType'],
          DiscountType.percent,
        ),
        wholesaleDiscountValue: toDouble(map['wholesaleDiscountValue']),
        wholesaleMinQty: toIntOrNull(map['wholesaleMinQty']),
        stock: toInt(map['stock']),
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

  // Retail (customer) price block.
  final double mrp;
  final double customerPrice;
  final DiscountType customerDiscountType;
  final double customerDiscountValue;

  // Wholesale price block.
  final double wholesaleMrp;
  final double wholesalePrice;
  final DiscountType wholesaleDiscountType;
  final double wholesaleDiscountValue;
  final int? wholesaleMinQty;

  final int stock;

  bool get inStock => stock > 0;

  String? get primaryImage => images.isEmpty ? null : images.first;

  Map<String, dynamic> toMap() => {
    'name': name,
    'description': description,
    'images': images,
    'category': category,
    'subCategory': subCategory,
    'packSize': packSize,
    'mrp': mrp,
    'customerPrice': customerPrice,
    'customerDiscountType': customerDiscountType.name,
    'customerDiscountValue': customerDiscountValue,
    'wholesaleMrp': wholesaleMrp,
    'wholesalePrice': wholesalePrice,
    'wholesaleDiscountType': wholesaleDiscountType.name,
    'wholesaleDiscountValue': wholesaleDiscountValue,
    'wholesaleMinQty': wholesaleMinQty,
    'stock': stock,
  };
}
