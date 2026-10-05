import 'enums.dart';
import 'model_utils.dart';

class DeliveryModel {
  const DeliveryModel({
    required this.id,
    required this.orderId,
    required this.partnerId,
    this.status = DeliveryStatus.assigned,
    this.otp,
    this.deliveredAt,
  });

  factory DeliveryModel.fromMap(String id, Map<String, dynamic> map) =>
      DeliveryModel(
        id: id,
        orderId: map['orderId'] as String? ?? '',
        partnerId: map['partnerId'] as String? ?? '',
        status: enumByName(
          DeliveryStatus.values,
          map['status'],
          DeliveryStatus.assigned,
        ),
        otp: map['otp'] as String?,
        deliveredAt: toDateTime(map['deliveredAt']),
      );

  final String id;
  final String orderId;
  final String partnerId;
  final DeliveryStatus status;

  /// Code the customer gives the delivery partner to confirm handover.
  final String? otp;
  final DateTime? deliveredAt;

  Map<String, dynamic> toMap() => {
    'orderId': orderId,
    'partnerId': partnerId,
    'status': status.name,
    'otp': otp,
    'deliveredAt': toTimestamp(deliveredAt),
  };
}
