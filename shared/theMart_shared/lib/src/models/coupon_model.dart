import 'enums.dart';
import 'model_utils.dart';

class CouponModel {
  const CouponModel({
    required this.id,
    required this.code,
    required this.type,
    required this.value,
    this.validFrom,
    this.validTo,
    this.usageLimit,
  });

  factory CouponModel.fromMap(String id, Map<String, dynamic> map) =>
      CouponModel(
        id: id,
        code: map['code'] as String? ?? '',
        type: enumByName(DiscountType.values, map['type'], DiscountType.fixed),
        value: toDouble(map['value']),
        validFrom: toDateTime(map['validFrom']),
        validTo: toDateTime(map['validTo']),
        usageLimit: toIntOrNull(map['usageLimit']),
      );

  final String id;
  final String code;
  final DiscountType type;
  final double value;
  final DateTime? validFrom;
  final DateTime? validTo;

  /// Maximum number of redemptions; null means unlimited.
  final int? usageLimit;

  /// Whether [at] falls inside the coupon's validity window. This is a
  /// display hint only: the server decides whether a coupon is applied.
  bool isValidAt(DateTime at) =>
      (validFrom == null || !at.isBefore(validFrom!)) &&
      (validTo == null || !at.isAfter(validTo!));

  Map<String, dynamic> toMap() => {
    'code': code,
    'type': type.name,
    'value': value,
    'validFrom': toTimestamp(validFrom),
    'validTo': toTimestamp(validTo),
    'usageLimit': usageLimit,
  };
}
