import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

/// Builds the partner's map: where they are and, during a delivery, the
/// store and the buyer. It keeps whichever of those are given in view.
typedef PartnerMapBuilder = Widget Function({
  GeoPoint? me,
  GeoPoint? store,
  GeoPoint? drop,
});

/// The real map.
Widget buildGooglePartnerMap({GeoPoint? me, GeoPoint? store, GeoPoint? drop}) =>
    _GooglePartnerMap(me: me, store: store, drop: drop);

class _GooglePartnerMap extends StatefulWidget {
  const _GooglePartnerMap({this.me, this.store, this.drop});

  final GeoPoint? me;
  final GeoPoint? store;
  final GeoPoint? drop;

  @override
  State<_GooglePartnerMap> createState() => _GooglePartnerMapState();
}

class _GooglePartnerMapState extends State<_GooglePartnerMap> {
  // Shown until the first position is known: the middle of Jaipur.
  static const _fallback = LatLng(26.9124, 75.7873);

  GoogleMapController? _controller;

  static LatLng _toLatLng(GeoPoint point) =>
      LatLng(point.latitude, point.longitude);

  List<LatLng> get _points => [
    for (final point in [widget.me, widget.store, widget.drop])
      if (point != null) _toLatLng(point),
  ];

  @override
  void didUpdateWidget(_GooglePartnerMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.me != oldWidget.me ||
        widget.store != oldWidget.store ||
        widget.drop != oldWidget.drop) {
      _frame();
    }
  }

  /// Moves the camera so every known point is on screen.
  void _frame() {
    final controller = _controller;
    final points = _points;
    if (controller == null || points.isEmpty) return;
    if (points.length == 1) {
      controller.animateCamera(CameraUpdate.newLatLng(points.single));
      return;
    }
    var south = points.first.latitude, north = points.first.latitude;
    var west = points.first.longitude, east = points.first.longitude;
    for (final point in points.skip(1)) {
      if (point.latitude < south) south = point.latitude;
      if (point.latitude > north) north = point.latitude;
      if (point.longitude < west) west = point.longitude;
      if (point.longitude > east) east = point.longitude;
    }
    controller.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(south, west),
          northeast: LatLng(north, east),
        ),
        56,
      ),
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.me;
    final store = widget.store;
    final drop = widget.drop;
    final points = _points;

    return GoogleMap(
      initialCameraPosition: CameraPosition(
        target: points.isEmpty ? _fallback : points.first,
        zoom: points.isEmpty ? 11 : 15,
      ),
      onMapCreated: (controller) {
        _controller = controller;
        _frame();
      },
      markers: {
        if (me != null)
          Marker(
            markerId: const MarkerId('me'),
            position: _toLatLng(me),
            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueAzure,
            ),
            infoWindow: const InfoWindow(title: 'You'),
          ),
        if (store != null)
          Marker(
            markerId: const MarkerId('store'),
            position: _toLatLng(store),
            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueOrange,
            ),
            infoWindow: const InfoWindow(title: 'Store'),
          ),
        if (drop != null)
          Marker(
            markerId: const MarkerId('drop'),
            position: _toLatLng(drop),
            infoWindow: const InfoWindow(title: 'Customer'),
          ),
      },
      myLocationButtonEnabled: false,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
    );
  }
}
