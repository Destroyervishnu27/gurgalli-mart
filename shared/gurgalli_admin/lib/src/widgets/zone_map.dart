import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

/// Builds the delivery-zone map: every zone as a circle around its store,
/// plus the zone being drawn. Tapping the map reports the point, which is
/// how a store location is picked.
typedef ZoneMapBuilder = Widget Function({
  required List<ZoneModel> zones,
  ZoneModel? draft,
  required ValueChanged<GeoPoint> onTap,
});

/// The real map, on OpenStreetMap tiles: no API key and no usage charge.
Widget buildOpenStreetZoneMap({
  required List<ZoneModel> zones,
  ZoneModel? draft,
  required ValueChanged<GeoPoint> onTap,
}) => _ZoneMap(zones: zones, draft: draft, onTap: onTap);

class _ZoneMap extends StatelessWidget {
  const _ZoneMap({
    required this.zones,
    required this.draft,
    required this.onTap,
  });

  final List<ZoneModel> zones;
  final ZoneModel? draft;
  final ValueChanged<GeoPoint> onTap;

  // Shown when there is nothing to centre on: the middle of Jaipur.
  static const _fallback = LatLng(26.9124, 75.7873);

  static LatLng _centre(ZoneModel zone) =>
      LatLng(zone.centerLat, zone.centerLng);

  @override
  Widget build(BuildContext context) {
    final draft = this.draft;
    // The saved copy of the zone being edited is hidden behind its draft.
    final shown = [
      for (final zone in zones)
        if (draft == null || zone.id != draft.id || draft.id.isEmpty) zone,
    ];
    final focus = draft ?? (zones.isEmpty ? null : zones.first);

    return FlutterMap(
      options: MapOptions(
        initialCenter: focus == null ? _fallback : _centre(focus),
        initialZoom: 12,
        onTap: (_, point) => onTap(GeoPoint(point.latitude, point.longitude)),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.gurgallimart.admin',
        ),
        CircleLayer(
          circles: [
            for (final zone in shown)
              CircleMarker(
                point: _centre(zone),
                radius: zone.radiusKm * 1000,
                useRadiusInMeter: true,
                color:
                    (zone.active
                            ? context.brand.primary
                            : AppColors.textSecondary)
                        .withValues(alpha: 0.15),
                borderColor: zone.active
                    ? context.brand.primary
                    : AppColors.textSecondary,
                borderStrokeWidth: 2,
              ),
            if (draft != null && draft.radiusKm > 0)
              CircleMarker(
                point: _centre(draft),
                radius: draft.radiusKm * 1000,
                useRadiusInMeter: true,
                color: AppColors.accent.withValues(alpha: 0.2),
                borderColor: AppColors.accent,
                borderStrokeWidth: 2,
              ),
          ],
        ),
        MarkerLayer(
          markers: [
            for (final zone in [...shown, ?draft])
              Marker(
                point: _centre(zone),
                width: 40,
                height: 40,
                alignment: Alignment.topCenter,
                child: Icon(
                  Icons.location_on,
                  size: 40,
                  color: identical(zone, draft)
                      ? AppColors.accent
                      : context.brand.primary,
                ),
              ),
          ],
        ),
        const SimpleAttributionWidget(
          source: Text('OpenStreetMap contributors'),
        ),
      ],
    );
  }
}
