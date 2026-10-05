import 'package:cloud_firestore/cloud_firestore.dart';

import 'enums.dart';
import 'model_utils.dart';

/// One delivery job: `deliveries/{id}`, created by the backend when an order
/// is offered to a delivery partner.
///
/// The handover code the customer reads out is deliberately not here: it is
/// kept where only the customer can read it, and is checked on the server.
class DeliveryModel {
  const DeliveryModel({
    required this.id,
    required this.orderId,
    required this.partnerId,
    required this.userId,
    this.partnerName = '',
    this.partnerPhone = '',
    this.status = DeliveryStatus.assigned,
    this.currentLocation,
    this.deliveredAt,
  });

  factory DeliveryModel.fromMap(String id, Map<String, dynamic> map) =>
      DeliveryModel(
        id: id,
        orderId: map['orderId'] as String? ?? '',
        partnerId: map['partnerId'] as String? ?? '',
        userId: map['userId'] as String? ?? '',
        partnerName: map['partnerName'] as String? ?? '',
        partnerPhone: map['partnerPhone'] as String? ?? '',
        status: enumByName(
          DeliveryStatus.values,
          map['status'],
          DeliveryStatus.assigned,
        ),
        currentLocation: map['currentLocation'] as GeoPoint?,
        deliveredAt: toDateTime(map['deliveredAt']),
      );

  final String id;
  final String orderId;
  final String partnerId;

  /// The buyer, so their app can follow the delivery.
  final String userId;
  final String partnerName;
  final String partnerPhone;
  final DeliveryStatus status;

  /// The partner's live location while this delivery is in progress.
  final GeoPoint? currentLocation;
  final DateTime? deliveredAt;

  Map<String, dynamic> toMap() => {
    'orderId': orderId,
    'partnerId': partnerId,
    'userId': userId,
    'partnerName': partnerName,
    'partnerPhone': partnerPhone,
    'status': status.name,
    'currentLocation': currentLocation,
    'deliveredAt': toTimestamp(deliveredAt),
  };
}
