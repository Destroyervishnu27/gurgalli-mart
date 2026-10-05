import 'enums.dart';
import 'model_utils.dart';

/// Both raw price blocks for a product, exactly as the admin entered them:
/// `products/{id}/private/pricing`.
///
/// Admin apps only. Security rules deny this document to every buyer, and
/// the Cloud Functions are the only code that turns it into a final price.
class ProductPricingModel {
  const ProductPricingModel({
    required this.mrp,
    required this.customerPrice,
    this.customerDiscountType = DiscountType.percent,
    this.customerDiscountValue = 0,
    required this.wholesaleMrp,
    required this.wholesalePrice,
    this.wholesaleDiscountType = DiscountType.percent,
    this.wholesaleDiscountValue = 0,
    this.wholesaleMinQty,
  });

  factory ProductPricingModel.fromMap(Map<String, dynamic> map) =>
      ProductPricingModel(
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
      );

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

  Map<String, dynamic> toMap() => {
    'mrp': mrp,
    'customerPrice': customerPrice,
    'customerDiscountType': customerDiscountType.name,
    'customerDiscountValue': customerDiscountValue,
    'wholesaleMrp': wholesaleMrp,
    'wholesalePrice': wholesalePrice,
    'wholesaleDiscountType': wholesaleDiscountType.name,
    'wholesaleDiscountValue': wholesaleDiscountValue,
    'wholesaleMinQty': wholesaleMinQty,
  };
}
