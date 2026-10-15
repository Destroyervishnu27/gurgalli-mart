import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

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

  /// What to tell the partner, who cannot go on duty without a location.
  String get message => switch (reason) {
    LocationFailure.serviceDisabled =>
      'Turn on location on your phone to go on duty.',
    LocationFailure.permissionDenied => 'Allow location access to go on duty.',
    LocationFailure.permissionDeniedForever =>
      'Location access is blocked. Allow it for this app in your phone '
          'settings.',
    LocationFailure.unavailable =>
      'We could not find your location. Try again in the open.',
  };
}

/// The device's GPS, behind an interface so screens can be tested without
/// it.
abstract class PartnerLocationService {
  /// Where the partner is now, asking for permission if needed. Throws
  /// [LocationException].
  Future<GeoPoint> current();

  /// The partner's position as they move, for as long as it is listened to.
  /// Call [current] first: this does not ask for permission.
  Stream<GeoPoint> watch();
}

class DevicePartnerLocationService implements PartnerLocationService {
  @override
  Future<GeoPoint> current() async {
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
      return GeoPoint(position.latitude, position.longitude);
    } catch (_) {
      throw const LocationException(LocationFailure.unavailable);
    }
  }

  @override
  Stream<GeoPoint> watch() {
    // A new position only after moving this far, so a partner standing
    // still does not keep writing to the database.
    const metres = 25;
    final settings = defaultTargetPlatform == TargetPlatform.android
        ? AndroidSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: metres,
            intervalDuration: const Duration(seconds: 10),
            // A foreground service, so positions keep coming while the
            // partner follows directions in a maps app.
            foregroundNotificationConfig: const ForegroundNotificationConfig(
              notificationTitle: 'Gurgalli Partner',
              notificationText: 'Sharing your location while you are on duty',
              enableWakeLock: true,
            ),
          )
        : const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: metres,
          );
    return Geolocator.getPositionStream(locationSettings: settings)
        .map((position) => GeoPoint(position.latitude, position.longitude));
  }
}
