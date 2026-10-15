import 'enums.dart';
import 'model_utils.dart';

/// The pricing the admin enters for a product:
/// `products/{id}/private/pricing`.
///
/// Admin apps only. Security rules deny this document to every buyer, and
/// the Cloud Functions are the only code that turns it into the price a
/// buyer pays: a retail customer pays the MRP minus the discount, and a
/// wholesaler pays the wholesale price.
class ProductPricingModel {
  const ProductPricingModel({
    this.purchasePrice = 0,
    required this.mrp,
    this.discountType = DiscountType.percent,
    this.discountValue = 0,
    required this.wholesalePrice,
    this.wholesaleMinQty = 0,
  });

  factory ProductPricingModel.fromMap(Map<String, dynamic> map) =>
      ProductPricingModel(
        purchasePrice: toDouble(map['purchasePrice']),
        mrp: toDouble(map['mrp']),
        discountType: enumByName(
          DiscountType.values,
          map['discountType'],
          DiscountType.percent,
        ),
        discountValue: toDouble(map['discountValue']),
        wholesalePrice: toDouble(map['wholesalePrice']),
        wholesaleMinQty: toInt(map['wholesaleMinQty']),
      );

  /// What the business paid for the product. For the admin's own records
  /// and profit reports; it never affects what a buyer pays.
  final double purchasePrice;

  final double mrp;

  /// The retail discount, taken off the [mrp].
  final DiscountType discountType;
  final double discountValue;

  /// What an approved wholesaler pays per unit.
  final double wholesalePrice;

  /// Minimum quantity a wholesaler must order; 0 means no minimum.
  final int wholesaleMinQty;

  Map<String, dynamic> toMap() => {
    'purchasePrice': purchasePrice,
    'mrp': mrp,
    'discountType': discountType.name,
    'discountValue': discountValue,
    'wholesalePrice': wholesalePrice,
    'wholesaleMinQty': wholesaleMinQty,
  };
}
