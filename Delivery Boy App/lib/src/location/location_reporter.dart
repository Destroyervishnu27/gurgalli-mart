import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:theMart_shared/the_mart_shared.dart';

import '../session/session_controller.dart';
import 'partner_location.dart';

/// Reports where the partner is, for as long as they are on duty or have a
/// delivery under way, and stops when neither is true.
///
/// The position goes to the partner's own document, which is how orders
/// find the nearest partner, and during a delivery to the delivery
/// document, which the buyer's tracking map follows.
class LocationReporter {
  LocationReporter({
    required this._session,
    required this._location,
    required this._partners,
    required this._deliveries,
  }) {
    _session.addListener(_sync);
    _sync();
  }

  final SessionController _session;
  final PartnerLocationService _location;
  final DeliveryPartnerRepository _partners;
  final DeliveryRepository _deliveries;

  StreamSubscription<GeoPoint>? _positions;

  /// The partner's latest known position, for the maps in the app.
  final ValueNotifier<GeoPoint?> position = ValueNotifier(null);

  bool get _shouldReport {
    if (_session.status != SessionStatus.ready) return false;
    final delivering = _delivering != null;
    return delivering || (_session.partner?.isOnline ?? false);
  }

  /// The delivery under way, once accepted; an unanswered offer is not one.
  DeliveryModel? get _delivering {
    final open = _session.openDelivery;
    return open == null || open.status == DeliveryStatus.assigned ? null : open;
  }

  void _sync() {
    if (_shouldReport) {
      _positions ??= _location.watch().listen(
        _report,
        onError: (Object error) => debugPrint('Location stream failed: $error'),
      );
    } else {
      _positions?.cancel();
      _positions = null;
    }
  }

  /// Records a position found another way, such as when going on duty.
  void seed(GeoPoint point) => position.value = point;

  Future<void> _report(GeoPoint point) async {
    position.value = point;
    final partner = _session.partner;
    if (partner == null) return;
    try {
      await _partners.updateLocation(partner.id, point);
      final delivering = _delivering;
      if (delivering != null) {
        await _deliveries.updateLocation(delivering.id, point);
      }
    } catch (error) {
      // The next position will be tried again.
      debugPrint('Location report failed: $error');
    }
  }

  void dispose() {
    _session.removeListener(_sync);
    _positions?.cancel();
    position.dispose();
  }
}
