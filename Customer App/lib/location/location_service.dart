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
      final area = <String>{
        if ((place.street ?? '').isNotEmpty) place.street!,
        if ((place.subLocality ?? '').isNotEmpty) place.subLocality!,
      }.join(', ');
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
