import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../location/location_service.dart';
import '../../providers.dart';
import '../../router.dart';
import 'address_details_sheet.dart';

/// Where the map opens before the shopper has chosen anywhere: central
/// Jaipur, the city Gurgalli Mart launches in.
const MapPoint _defaultMapCenter = MapPoint(26.9124, 75.7873);

/// Set Delivery Location (Requirements doc, wireframe 4): a map with a pin,
/// a search box, "use my current location", and the saved addresses with
/// whether each is currently serviceable. Every choice is checked against
/// the delivery zones on the server before it is accepted.
class SetLocationScreen extends ConsumerStatefulWidget {
  const SetLocationScreen({super.key});

  @override
  ConsumerState<SetLocationScreen> createState() => _SetLocationScreenState();
}

class _SetLocationScreenState extends ConsumerState<SetLocationScreen> {
  final _searchController = TextEditingController();
  final Map<String, Future<bool>> _savedServiceability = {};

  late MapPoint _center;
  PlaceDescription? _place;
  int _describeGeneration = 0;
  bool _describing = false;
  bool _locating = false;
  bool _searching = false;
  bool _confirming = false;
  String? _busyAddressId;

  @override
  void initState() {
    super.initState();
    final session = ref.read(sessionProvider);
    final saved = session.user?.addresses ?? const <AddressModel>[];
    _center = saved.isEmpty
        ? _defaultMapCenter
        : MapPoint(saved.first.lat, saved.first.lng);
    for (final address in saved) {
      _savedServiceability[address.id] = session
          .isServiceable(lat: address.lat, lng: address.lng)
          .catchError((Object _) => false);
    }
    _describe(_center);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Looks up the address under the pin; only the latest lookup counts.
  Future<void> _describe(MapPoint point) async {
    final generation = ++_describeGeneration;
    setState(() => _describing = true);
    final place = await ref.read(locationServiceProvider).describe(point);
    if (!mounted || generation != _describeGeneration) return;
    setState(() {
      _place = place;
      _describing = false;
    });
  }

  void _moveTo(MapPoint point) {
    setState(() => _center = point);
    _describe(point);
  }

  Future<void> _useCurrentLocation() async {
    setState(() => _locating = true);
    try {
      _moveTo(await ref.read(locationServiceProvider).currentPosition());
    } on LocationException catch (error) {
      _showMessage(switch (error.reason) {
        LocationFailure.serviceDisabled =>
          'Turn on location on your phone, then try again.',
        LocationFailure.permissionDenied =>
          'Allow location access to use your current location.',
        LocationFailure.permissionDeniedForever =>
          'Location access is blocked. Allow it for Gurgalli Mart in your '
              'phone settings.',
        LocationFailure.unavailable =>
          'We could not find your location. Move the map to your address '
              'instead.',
      });
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _search(String query) async {
    if (query.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() => _searching = true);
    final point = await ref.read(locationServiceProvider).search(query.trim());
    if (!mounted) return;
    setState(() => _searching = false);
    if (point == null) {
      _showMessage('We could not find “${query.trim()}”. Try a nearby area.');
    } else {
      _moveTo(point);
    }
  }

  /// Checks a location with the server. Returns null if the check itself
  /// failed (and tells the shopper).
  Future<bool?> _checkServiceable(MapPoint point) async {
    try {
      return await ref
          .read(sessionProvider)
          .isServiceable(lat: point.lat, lng: point.lng);
    } catch (_) {
      _showMessage('We could not check that address. Please try again.');
      return null;
    }
  }

  Future<void> _save(AddressModel address) async {
    try {
      await ref.read(sessionProvider).setDeliveryAddress(address);
    } catch (_) {
      _showMessage('We could not save that address. Please try again.');
    }
  }

  Future<void> _confirmPin() async {
    final point = _center;
    setState(() => _confirming = true);
    final serviceable = await _checkServiceable(point);
    if (!mounted) return;
    setState(() => _confirming = false);
    if (serviceable == null) return;
    if (!serviceable) {
      context.push(Routes.outOfService, extra: point);
      return;
    }
    final address = await showAddressDetailsSheet(
      context,
      point: point,
      place: _place,
    );
    if (address != null) await _save(address);
  }

  Future<void> _useSavedAddress(AddressModel address) async {
    final point = MapPoint(address.lat, address.lng);
    setState(() => _busyAddressId = address.id);
    final serviceable = await _checkServiceable(point);
    if (!mounted) return;
    setState(() => _busyAddressId = null);
    if (serviceable == null) return;
    if (serviceable) {
      await _save(address);
    } else {
      context.push(Routes.outOfService, extra: point);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final buildMap = ref.watch(deliveryMapBuilderProvider);
    final textTheme = Theme.of(context).textTheme;
    final saved = session.user?.addresses ?? const <AddressModel>[];
    // Reached from Home to change address: going back keeps the current one.
    final canGoBack = session.deliveryAddress != null;

    return PopScope(
      canPop: !canGoBack,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) session.keepDeliveryAddress();
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: canGoBack
              ? BackButton(onPressed: session.keepDeliveryAddress)
              : null,
          title: const Text('Set your location'),
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.all(AppSpacing.lg),
          child: AppButton(
            label: 'Confirm location',
            expand: true,
            isLoading: _confirming,
            onPressed: _confirmPin,
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              child: SizedBox(
                height: 260,
                child: buildMap(center: _center, onCenterChanged: _moveTo),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onSubmitted: _search,
              decoration: InputDecoration(
                hintText: 'Search area, street name...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searching
                    ? const Padding(
                        padding: EdgeInsets.all(AppSpacing.md),
                        child: SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Card(
              child: ListTile(
                leading: _locating
                    ? const SizedBox.square(
                        dimension: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location, color: AppColors.primary),
                title: Text(
                  'Use my current location',
                  style: textTheme.titleSmall,
                ),
                subtitle: Text(
                  _describing
                      ? 'Finding address...'
                      : _place?.summary.isNotEmpty == true
                      ? 'Pin: ${_place!.summary}'
                      : 'Move the map so the pin is on your address',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: _locating ? null : _useCurrentLocation,
              ),
            ),
            if (saved.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              Text('Saved Addresses', style: textTheme.titleMedium),
              const Divider(),
              for (final address in saved)
                _SavedAddressTile(
                  address: address,
                  serviceable: _savedServiceability[address.id],
                  busy: _busyAddressId == address.id,
                  onTap: () => _useSavedAddress(address),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SavedAddressTile extends StatelessWidget {
  const _SavedAddressTile({
    required this.address,
    required this.serviceable,
    required this.busy,
    required this.onTap,
  });

  final AddressModel address;
  final Future<bool>? serviceable;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final details = [
      address.line1,
      if ((address.line2 ?? '').isNotEmpty) address.line2!,
      address.city,
    ].join(', ');

    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(address.label, style: textTheme.titleSmall),
      subtitle: Text(details, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: busy
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : FutureBuilder<bool>(
              future: serviceable,
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const SizedBox.shrink();
                return _ServiceabilityBadge(serviceable: snapshot.data!);
              },
            ),
      onTap: busy ? null : onTap,
    );
  }
}

class _ServiceabilityBadge extends StatelessWidget {
  const _ServiceabilityBadge({required this.serviceable});

  final bool serviceable;

  @override
  Widget build(BuildContext context) {
    final color = serviceable ? AppColors.success : AppColors.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: color),
      ),
      child: Text(
        serviceable ? 'Serviceable' : 'Not serviceable',
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}
