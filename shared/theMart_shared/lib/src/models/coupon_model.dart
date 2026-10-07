import 'enums.dart';
import 'model_utils.dart';

/// A discount code: `coupons/{id}`, managed by the admin.
///
/// The app shows coupons and previews what one would save, but the server
/// alone decides whether a coupon applies and how much it takes off.
class CouponModel {
  const CouponModel({
    required this.id,
    required this.code,
    this.description = '',
    required this.type,
    required this.value,
    this.minOrderValue = 0,
    this.validFrom,
    this.validTo,
    this.usageLimit,
    this.usedCount = 0,
    this.active = true,
  });

  factory CouponModel.fromMap(String id, Map<String, dynamic> map) =>
      CouponModel(
        id: id,
        code: map['code'] as String? ?? '',
        description: map['description'] as String? ?? '',
        type: enumByName(DiscountType.values, map['type'], DiscountType.fixed),
        value: toDouble(map['value']),
        minOrderValue: toDouble(map['minOrderValue']),
        validFrom: toDateTime(map['validFrom']),
        validTo: toDateTime(map['validTo']),
        usageLimit: toIntOrNull(map['usageLimit']),
        usedCount: toInt(map['usedCount']),
        active: map['active'] as bool? ?? true,
      );

  final String id;

  /// What the shopper enters; stored upper-case.
  final String code;

  /// A line for the shopper, e.g. "₹50 off orders above ₹300".
  final String description;
  final DiscountType type;
  final double value;

  /// The items must be worth at least this much for the coupon to apply.
  final double minOrderValue;
  final DateTime? validFrom;
  final DateTime? validTo;

  /// Maximum number of redemptions; null means unlimited.
  final int? usageLimit;

  /// How many orders have used it so far; counted by the server.
  final int usedCount;

  /// False when the admin has switched the coupon off.
  final bool active;

  /// Whether [at] falls inside the coupon's validity window.
  bool isValidAt(DateTime at) =>
      (validFrom == null || !at.isBefore(validFrom!)) &&
      (validTo == null || !at.isAfter(validTo!));

  /// Whether the coupon is worth offering to a shopper at [at]: switched
  /// on, in date, and not used up.
  bool isAvailableAt(DateTime at) =>
      active &&
      isValidAt(at) &&
      (usageLimit == null || usedCount < usageLimit!);

  /// What the coupon would take off items worth [itemTotal], for showing a
  /// bill before the order is placed. Zero if the items are below
  /// [minOrderValue]. The server works out the real discount.
  double previewDiscount(double itemTotal) {
    if (itemTotal < minOrderValue) return 0;
    final discount = type == DiscountType.percent
        ? itemTotal * value / 100
        : value;
    return discount > itemTotal ? itemTotal : discount;
  }

  Map<String, dynamic> toMap() => {
    'code': code,
    'description': description,
    'type': type.name,
    'value': value,
    'minOrderValue': minOrderValue,
    'validFrom': toTimestamp(validFrom),
    'validTo': toTimestamp(validTo),
    'usageLimit': usageLimit,
    'usedCount': usedCount,
    'active': active,
  };
}
