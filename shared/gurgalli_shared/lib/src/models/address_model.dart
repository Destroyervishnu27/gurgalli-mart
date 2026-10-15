import 'model_utils.dart';

class AddressModel {
  const AddressModel({
    required this.id,
    required this.label,
    required this.line1,
    this.line2,
    this.landmark,
    required this.city,
    required this.pincode,
    required this.lat,
    required this.lng,
  });

  factory AddressModel.fromMap(Map<String, dynamic> map) => AddressModel(
    id: map['id'] as String? ?? '',
    label: map['label'] as String? ?? '',
    line1: map['line1'] as String? ?? '',
    line2: map['line2'] as String?,
    landmark: map['landmark'] as String?,
    city: map['city'] as String? ?? '',
    pincode: map['pincode'] as String? ?? '',
    lat: toDouble(map['lat']),
    lng: toDouble(map['lng']),
  );

  final String id;

  /// e.g. "Home", "Work", "Shop".
  final String label;
  final String line1;
  final String? line2;
  final String? landmark;
  final String city;
  final String pincode;

  /// Serviceability is decided from these coordinates by the
  /// `checkServiceability` Cloud Function, never from [pincode].
  final double lat;
  final double lng;

  Map<String, dynamic> toMap() => {
    'id': id,
    'label': label,
    'line1': line1,
    'line2': line2,
    'landmark': landmark,
    'city': city,
    'pincode': pincode,
    'lat': lat,
    'lng': lng,
  };
}
