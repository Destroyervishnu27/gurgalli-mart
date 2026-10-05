import 'package:cloud_firestore/cloud_firestore.dart';

import 'enums.dart';
import 'model_utils.dart';

class DeliveryPartnerModel {
  const DeliveryPartnerModel({
    required this.id,
    required this.name,
    required this.phone,
    this.kycStatus = KycStatus.pending,
    this.vehicleType,
    this.isOnline = false,
    this.currentLocation,
  });

  factory DeliveryPartnerModel.fromMap(String id, Map<String, dynamic> map) =>
      DeliveryPartnerModel(
        id: id,
        name: map['name'] as String? ?? '',
        phone: map['phone'] as String? ?? '',
        kycStatus: enumByName(
          KycStatus.values,
          map['kycStatus'],
          KycStatus.pending,
        ),
        vehicleType: map['vehicleType'] as String?,
        isOnline: map['isOnline'] as bool? ?? false,
        currentLocation: map['currentLocation'] as GeoPoint?,
      );

  final String id;
  final String name;
  final String phone;
  final KycStatus kycStatus;

  /// e.g. "bike", "scooter", "bicycle".
  final String? vehicleType;

  /// The duty toggle. Orders are only offered to partners who are online.
  final bool isOnline;
  final GeoPoint? currentLocation;

  Map<String, dynamic> toMap() => {
    'name': name,
    'phone': phone,
    'kycStatus': kycStatus.name,
    'vehicleType': vehicleType,
    'isOnline': isOnline,
    'currentLocation': currentLocation,
  };
}
