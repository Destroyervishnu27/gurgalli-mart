import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import 'location_service.dart';

/// Builds the map used to pick a delivery location. The pin stays fixed in
/// the middle and the map moves under it: [onCenterChanged] reports where
/// the user has dragged to, and changing [center] moves the map there.
typedef DeliveryMapBuilder = Widget Function({
  required MapPoint center,
  required ValueChanged<MapPoint> onCenterChanged,
});

Widget buildGoogleDeliveryMap({
  required MapPoint center,
  required ValueChanged<MapPoint> onCenterChanged,
}) => _GoogleDeliveryMap(center: center, onCenterChanged: onCenterChanged);

class _GoogleDeliveryMap extends StatefulWidget {
  const _GoogleDeliveryMap({
    required this.center,
    required this.onCenterChanged,
  });

  final MapPoint center;
  final ValueChanged<MapPoint> onCenterChanged;

  @override
  State<_GoogleDeliveryMap> createState() => _GoogleDeliveryMapState();
}

class _GoogleDeliveryMapState extends State<_GoogleDeliveryMap> {
  GoogleMapController? _controller;
  late LatLng _cameraTarget = _toLatLng(widget.center);

  static LatLng _toLatLng(MapPoint point) => LatLng(point.lat, point.lng);

  @override
  void didUpdateWidget(_GoogleDeliveryMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Move only when the parent asks for somewhere the camera is not already
    // looking, so a drag reported upwards does not bounce back as a move.
    final wanted = _toLatLng(widget.center);
    if (wanted != _cameraTarget) {
      _cameraTarget = wanted;
      _controller?.animateCamera(CameraUpdate.newLatLng(wanted));
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        GoogleMap(
          initialCameraPosition: CameraPosition(
            target: _cameraTarget,
            zoom: 15,
          ),
          onMapCreated: (controller) => _controller = controller,
          onCameraMove: (position) => _cameraTarget = position.target,
          onCameraIdle: () => widget.onCenterChanged(
            MapPoint(_cameraTarget.latitude, _cameraTarget.longitude),
          ),
          myLocationButtonEnabled: false,
          zoomControlsEnabled: false,
          mapToolbarEnabled: false,
        ),
        // Lifted by half its height so the pin's tip marks the centre.
        Padding(
          padding: EdgeInsets.only(bottom: 36),
          child: Icon(
            Icons.location_on,
            size: 36,
            color: context.brand.primary,
          ),
        ),
      ],
    );
  }
}
