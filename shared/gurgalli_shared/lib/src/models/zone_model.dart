import 'model_utils.dart';

/// An admin-defined delivery zone: a fixed radius around one store.
///
/// This model is for displaying and editing zones in the Admin apps. Whether
/// an address is serviceable is decided only by the `checkServiceability`
/// Cloud Function, never by distance maths on the device.
class ZoneModel {
  const ZoneModel({
    required this.id,
    required this.name,
    required this.storeId,
    this.storeAddress,
    required this.centerLat,
    required this.centerLng,
    required this.radiusKm,
    this.active = true,
  });

  factory ZoneModel.fromMap(String id, Map<String, dynamic> map) => ZoneModel(
    id: id,
    name: map['name'] as String? ?? '',
    storeId: map['storeId'] as String? ?? '',
    storeAddress: map['storeAddress'] as String?,
    centerLat: toDouble(map['centerLat']),
    centerLng: toDouble(map['centerLng']),
    radiusKm: toDouble(map['radiusKm']),
    active: map['active'] as bool? ?? false,
  );

  final String id;
  final String name;
  final String storeId;

  /// The store's street address, shown to buyers who choose to collect
  /// their order.
  final String? storeAddress;
  final double centerLat;
  final double centerLng;
  final double radiusKm;
  final bool active;

  Map<String, dynamic> toMap() => {
    'name': name,
    'storeId': storeId,
    'storeAddress': storeAddress,
    'centerLat': centerLat,
    'centerLng': centerLng,
    'radiusKm': radiusKm,
    'active': active,
  };
}
