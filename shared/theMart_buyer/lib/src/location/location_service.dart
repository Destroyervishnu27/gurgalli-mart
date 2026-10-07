import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

/// A latitude/longitude pair.
class MapPoint {
  const MapPoint(this.lat, this.lng);

  final double lat;
  final double lng;
}

/// A human-readable description of a point on the map.
class PlaceDescription {
  const PlaceDescription({
    required this.area,
    required this.city,
    required this.pincode,
  });

  /// Street or locality, e.g. "80 Feet Road, Mahesh Nagar".
  final String area;
  final String city;
  final String pincode;

  String get summary =>
      [area, city, pincode].where((part) => part.isNotEmpty).join(', ');
}

enum LocationFailure {
  /// Location is switched off on the device.
  serviceDisabled,
  permissionDenied,

  /// Denied with "don't ask again"; only the system settings can undo it.
  permissionDeniedForever,
  unavailable,
}

class LocationException implements Exception {
  const LocationException(this.reason);

  final LocationFailure reason;
}

/// A Google Maps "plus code" such as `WQ6P+XW7`.
final _plusCode = RegExp(
  r'^[23456789CFGHJMPQRVWX]{2,8}\+[23456789CFGHJMPQRVWX]{2,3}$',
  caseSensitive: false,
);

/// The street-and-locality part of a geocoded address.
///
/// Android's geocoder puts the whole formatted address in `street`
/// ("E-18, Chayadeep Colony, Mahesh Nagar, Jaipur, Rajasthan 302015, India").
/// The city and pincode are stored separately, so they, the state, and the
/// country are dropped here rather than shown twice. Where it has no house
/// number it starts with a map code ("WQ6P+XW7"), which means nothing to a
/// shopper or a delivery partner, so that goes too.
String areaFromGeocoder({
  String? street,
  String? thoroughfare,
  String? subLocality,
  String? city,
  String? state,
  String? pincode,
  String? country,
}) {
  bool present(String? value) => value != null && value.trim().isNotEmpty;
  bool same(String a, String? b) =>
      present(b) && a.toLowerCase() == b!.trim().toLowerCase();

  final parts = <String>[];
  for (final raw in (street ?? '').split(',')) {
    final part = raw.trim();
    if (part.isEmpty || _plusCode.hasMatch(part)) continue;
    if (same(part, city) || same(part, state) || same(part, country)) continue;
    if (present(pincode) && part.contains(pincode!.trim())) continue;
    if (!parts.any((kept) => kept.toLowerCase() == part.toLowerCase())) {
      parts.add(part);
    }
  }
  if (parts.isEmpty) {
    for (final fallback in [thoroughfare, subLocality]) {
      if (present(fallback) && !parts.contains(fallback!.trim())) {
        parts.add(fallback.trim());
      }
    }
  }
  return parts.join(', ');
}

/// The device's GPS and geocoder, behind an interface so screens can be
/// tested without either.
abstract class LocationService {
  /// The device's current position. Throws [LocationException].
  Future<MapPoint> currentPosition();

  /// The address at [point], or null if the geocoder has none.
  Future<PlaceDescription?> describe(MapPoint point);

  /// The location of a typed area or street name, or null if not found.
  Future<MapPoint?> search(String query);
}

class DeviceLocationService implements LocationService {
  // The operating system's own geocoder: free, and needs no API key.
  late final Geocoding _geocoding = Geocoding();

  @override
  Future<MapPoint> currentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationException(LocationFailure.serviceDisabled);
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationException(LocationFailure.permissionDeniedForever);
    }
    if (permission == LocationPermission.denied) {
      throw const LocationException(LocationFailure.permissionDenied);
    }
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return MapPoint(position.latitude, position.longitude);
    } catch (_) {
      throw const LocationException(LocationFailure.unavailable);
    }
  }

  @override
  Future<PlaceDescription?> describe(MapPoint point) async {
    try {
      final placemarks = await _geocoding.placemarkFromCoordinates(
        point.lat,
        point.lng,
      );
      if (placemarks.isEmpty) return null;
      final place = placemarks.first;
      final area = areaFromGeocoder(
        street: place.street,
        thoroughfare: place.thoroughfare,
        subLocality: place.subLocality,
        city: place.locality,
        state: place.administrativeArea,
        pincode: place.postalCode,
        country: place.country,
      );
      return PlaceDescription(
        area: area,
        city: place.locality ?? '',
        pincode: place.postalCode ?? '',
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<MapPoint?> search(String query) async {
    try {
      final locations = await _geocoding.locationFromAddress(query);
      if (locations.isEmpty) return null;
      return MapPoint(locations.first.latitude, locations.first.longitude);
    } catch (_) {
      return null;
    }
  }
}
