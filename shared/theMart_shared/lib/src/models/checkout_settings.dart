import 'model_utils.dart';

/// Admin-set checkout configuration: `settings/checkout`.
///
/// The fees here are shown to the buyer before they order; the server reads
/// the same document when it prices the order, so the two agree.
class CheckoutSettings {
  const CheckoutSettings({
    this.deliveryFee = 0,
    this.handlingFee = 0,
    this.slotStartHour = 8,
    this.slotEndHour = 22,
    this.slotHours = 2,
    this.banner,
  });

  factory CheckoutSettings.fromMap(Map<String, dynamic> map) =>
      CheckoutSettings(
        deliveryFee: toDouble(map['deliveryFee']),
        handlingFee: toDouble(map['handlingFee']),
        slotStartHour: toInt(map['slotStartHour'], 8),
        slotEndHour: toInt(map['slotEndHour'], 22),
        slotHours: toInt(map['slotHours'], 2),
        banner: map['banner'] as String?,
      );

  /// Charged on Home Delivery orders only.
  final double deliveryFee;

  /// Charged on every order.
  final double handlingFee;

  /// Delivery and pickup slots run from [slotStartHour] to [slotEndHour]
  /// (24-hour clock), each [slotHours] long.
  final int slotStartHour;
  final int slotEndHour;
  final int slotHours;

  /// An optional line shown at checkout, e.g. a minimum-discount promise.
  final String? banner;

  Map<String, dynamic> toMap() => {
    'deliveryFee': deliveryFee,
    'handlingFee': handlingFee,
    'slotStartHour': slotStartHour,
    'slotEndHour': slotEndHour,
    'slotHours': slotHours,
    'banner': banner,
  };
}
