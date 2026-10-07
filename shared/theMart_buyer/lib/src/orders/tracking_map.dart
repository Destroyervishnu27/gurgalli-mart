import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../location/location_service.dart';

/// The real tracking map: a marker on the delivery address and, when known,
/// one on the delivery partner. It follows the partner as they move.
Widget buildGoogleTrackingMap({
  required MapPoint destination,
  MapPoint? partner,
}) => _GoogleTrackingMap(destination: destination, partner: partner);

class _GoogleTrackingMap extends StatefulWidget {
  const _GoogleTrackingMap({required this.destination, required this.partner});

  final MapPoint destination;
  final MapPoint? partner;

  @override
  State<_GoogleTrackingMap> createState() => _GoogleTrackingMapState();
}

class _GoogleTrackingMapState extends State<_GoogleTrackingMap> {
  GoogleMapController? _controller;

  static LatLng _toLatLng(MapPoint point) => LatLng(point.lat, point.lng);

  @override
  void didUpdateWidget(_GoogleTrackingMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final partner = widget.partner;
    final moved =
        partner != null &&
        (partner.lat != oldWidget.partner?.lat ||
            partner.lng != oldWidget.partner?.lng);
    if (moved) {
      _controller?.animateCamera(CameraUpdate.newLatLng(_toLatLng(partner)));
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final partner = widget.partner;
    return GoogleMap(
      initialCameraPosition: CameraPosition(
        target: _toLatLng(partner ?? widget.destination),
        zoom: 14,
      ),
      onMapCreated: (controller) => _controller = controller,
      markers: {
        Marker(
          markerId: const MarkerId('destination'),
          position: _toLatLng(widget.destination),
          infoWindow: const InfoWindow(title: 'Your address'),
        ),
        if (partner != null)
          Marker(
            markerId: const MarkerId('partner'),
            position: _toLatLng(partner),
            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueAzure,
            ),
            infoWindow: const InfoWindow(title: 'Delivery partner'),
          ),
      },
      myLocationButtonEnabled: false,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
    );
  }
}
