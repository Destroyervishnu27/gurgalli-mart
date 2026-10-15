import 'package:cloud_firestore/cloud_firestore.dart';

import 'enums.dart';
import 'model_utils.dart';

/// One delivery job: `deliveries/{id}`, created by the backend when an order
/// is offered to a delivery partner, and moved forward only by the
/// `updateDeliveryStatus` Cloud Function.
///
/// It carries everything the partner's app shows about the job, so the
/// partner never needs the order itself. The handover code the buyer reads
/// out is deliberately not here: it is kept where only the buyer can read
/// it, and is checked on the server.
class DeliveryModel {
  const DeliveryModel({
    required this.id,
    required this.orderId,
    required this.partnerId,
    required this.userId,
    this.partnerName = '',
    this.partnerPhone = '',
    this.status = DeliveryStatus.assigned,
    this.earning = 0,
    this.distanceKm = 0,
    this.cashToCollect = 0,
    this.itemCount = 0,
    this.storeName = '',
    this.storeAddress = '',
    this.storeLocation,
    this.dropAddress = '',
    this.dropLocation,
    this.customerName = '',
    this.customerPhone = '',
    this.currentLocation,
    this.createdAt,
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
        earning: toDouble(map['earning']),
        distanceKm: toDouble(map['distanceKm']),
        cashToCollect: toDouble(map['cashToCollect']),
        itemCount: toInt(map['itemCount']),
        storeName: map['storeName'] as String? ?? '',
        storeAddress: map['storeAddress'] as String? ?? '',
        storeLocation: _point(map['storeLat'], map['storeLng']),
        dropAddress: map['dropAddress'] as String? ?? '',
        dropLocation: _point(map['dropLat'], map['dropLng']),
        customerName: map['customerName'] as String? ?? '',
        customerPhone: map['customerPhone'] as String? ?? '',
        currentLocation: map['currentLocation'] as GeoPoint?,
        createdAt: toDateTime(map['createdAt']),
        deliveredAt: toDateTime(map['deliveredAt']),
      );

  static GeoPoint? _point(Object? lat, Object? lng) => lat is num && lng is num
      ? GeoPoint(lat.toDouble(), lng.toDouble())
      : null;

  final String id;
  final String orderId;
  final String partnerId;

  /// The buyer, so their app can follow the delivery.
  final String userId;
  final String partnerName;
  final String partnerPhone;
  final DeliveryStatus status;

  /// What the partner is paid for this delivery, in rupees.
  final double earning;

  /// From the store to the buyer, in a straight line.
  final double distanceKm;

  /// The bill the partner collects in cash at the door.
  final double cashToCollect;
  final int itemCount;

  /// Where the order is collected from.
  final String storeName;
  final String storeAddress;
  final GeoPoint? storeLocation;

  /// Where it goes.
  final String dropAddress;
  final GeoPoint? dropLocation;
  final String customerName;
  final String customerPhone;

  /// The partner's live location while this delivery is in progress.
  final GeoPoint? currentLocation;
  final DateTime? createdAt;
  final DateTime? deliveredAt;

  /// Offered or under way: the partner still has something to do.
  bool get isOpen =>
      status == DeliveryStatus.assigned ||
      status == DeliveryStatus.accepted ||
      status == DeliveryStatus.pickedUp;

  Map<String, dynamic> toMap() => {
    'orderId': orderId,
    'partnerId': partnerId,
    'userId': userId,
    'partnerName': partnerName,
    'partnerPhone': partnerPhone,
    'status': status.name,
    'earning': earning,
    'distanceKm': distanceKm,
    'cashToCollect': cashToCollect,
    'itemCount': itemCount,
    'storeName': storeName,
    'storeAddress': storeAddress,
    'storeLat': storeLocation?.latitude,
    'storeLng': storeLocation?.longitude,
    'dropAddress': dropAddress,
    'dropLat': dropLocation?.latitude,
    'dropLng': dropLocation?.longitude,
    'customerName': customerName,
    'customerPhone': customerPhone,
    'currentLocation': currentLocation,
    'createdAt': toTimestamp(createdAt),
    'deliveredAt': toTimestamp(deliveredAt),
  };
}
