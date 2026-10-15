import 'model_utils.dart';

/// The only price a buyer app is allowed to render: the result of the
/// `resolveProductPrice` Cloud Function for the signed-in user's account
/// type.
class ResolvedPrice {
  const ResolvedPrice({
    required this.mrp,
    required this.finalPrice,
    this.minQty,
  });

  factory ResolvedPrice.fromMap(Map<String, dynamic> map) => ResolvedPrice(
    mrp: toDouble(map['mrp']),
    finalPrice: toDouble(map['finalPrice']),
    minQty: toIntOrNull(map['minQty']),
  );

  final double mrp;
  final double finalPrice;

  /// Minimum order quantity, where one is configured (wholesale only).
  final int? minQty;

  bool get hasDiscount => finalPrice < mrp;

  Map<String, dynamic> toMap() => {
    'mrp': mrp,
    'finalPrice': finalPrice,
    'minQty': minQty,
  };
}
