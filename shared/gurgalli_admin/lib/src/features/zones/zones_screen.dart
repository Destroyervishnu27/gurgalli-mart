import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../providers.dart';
import '../../widgets/admin_page.dart';

/// Delivery Zone Management (Requirements doc, Admin wireframe 7b): a zone
/// is a store and a radius around it. An address can be served only if it
/// is inside an active zone, which the server checks; this screen is where
/// the zones are drawn.
class ZonesScreen extends ConsumerStatefulWidget {
  const ZonesScreen({super.key});

  @override
  ConsumerState<ZonesScreen> createState() => _ZonesScreenState();
}

class _ZonesScreenState extends ConsumerState<ZonesScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _storeId = TextEditingController();
  final _storeAddress = TextEditingController();
  final _lat = TextEditingController();
  final _lng = TextEditingController();
  final _radius = TextEditingController();

  /// The zone being edited; empty to add one.
  String _editingId = '';
  bool _active = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    // The draft circle on the map follows the form as it is typed.
    for (final controller in [_lat, _lng, _radius]) {
      controller.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _storeId,
      _storeAddress,
      _lat,
      _lng,
      _radius,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  static String _show(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toString();

  void _edit(ZoneModel zone) => setState(() {
    _editingId = zone.id;
    _name.text = zone.name;
    _storeId.text = zone.storeId;
    _storeAddress.text = zone.storeAddress ?? '';
    _lat.text = '${zone.centerLat}';
    _lng.text = '${zone.centerLng}';
    _radius.text = _show(zone.radiusKm);
    _active = zone.active;
  });

  void _clear() => setState(() {
    _editingId = '';
    for (final controller in [
      _name,
      _storeId,
      _storeAddress,
      _lat,
      _lng,
      _radius,
    ]) {
      controller.clear();
    }
    _active = true;
  });

  /// The zone as the form has it, if it is complete enough to draw.
  ZoneModel? get _draft {
    final lat = double.tryParse(_lat.text.trim());
    final lng = double.tryParse(_lng.text.trim());
    if (lat == null || lng == null || lat.abs() > 90 || lng.abs() > 180) {
      return null;
    }
    return ZoneModel(
      id: _editingId,
      name: _name.text.trim(),
      storeId: _storeId.text.trim(),
      storeAddress: _storeAddress.text.trim().isEmpty
          ? null
          : _storeAddress.text.trim(),
      centerLat: lat,
      centerLng: lng,
      radiusKm: double.tryParse(_radius.text.trim()) ?? 0,
      active: _active,
    );
  }

  static String? _required(String? value) =>
      (value ?? '').trim().isEmpty ? 'Required' : null;

  static String? _validLat(String? value) {
    final lat = double.tryParse((value ?? '').trim());
    return lat == null || lat.abs() > 90 ? 'Tap the map, or enter it' : null;
  }

  static String? _validLng(String? value) {
    final lng = double.tryParse((value ?? '').trim());
    return lng == null || lng.abs() > 180 ? 'Tap the map, or enter it' : null;
  }

  static String? _validRadius(String? value) {
    final radius = double.tryParse((value ?? '').trim());
    if (radius == null || radius <= 0) return 'Enter a radius in km';
    return radius > 50 ? 'At most 50 km' : null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final zone = _draft;
    if (zone == null) return;
    setState(() => _saving = true);
    try {
      await ref.read(zoneRepositoryProvider).save(zone);
      showMessage(ref, '${zone.name} saved.');
      _clear();
    } catch (_) {
      showMessage(ref, 'We could not save the zone. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final decimal = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]'))];

    return AdminPage(
      title: 'Delivery Zones',
      actions: [
        FilledButton.icon(
          onPressed: _clear,
          icon: const Icon(Icons.add),
          label: const Text('Add Zone'),
        ),
      ],
      children: [
        AsyncPanel<List<ZoneModel>>(
          value: ref.watch(zonesProvider),
          builder: (zones) {
            final map = ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              child: SizedBox(
                height: 420,
                child: ref.watch(zoneMapBuilderProvider)(
                  zones: zones,
                  draft: _draft,
                  onTap: (point) {
                    _lat.text = point.latitude.toStringAsFixed(6);
                    _lng.text = point.longitude.toStringAsFixed(6);
                  },
                ),
              ),
            );
            final form = Panel(
              title: _editingId.isEmpty ? 'Add Zone' : 'Edit Zone',
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: _name,
                      validator: _required,
                      decoration: const InputDecoration(
                        labelText: 'Zone Name',
                        hintText: 'Malviya Nagar Zone',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      controller: _storeId,
                      validator: _required,
                      decoration: const InputDecoration(
                        labelText: 'Store',
                        hintText: 'Malviya Nagar DS',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      controller: _storeAddress,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Store Address',
                        helperText:
                            'Shown to buyers who collect, and to partners',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _lat,
                            inputFormatters: decimal,
                            validator: _validLat,
                            decoration: const InputDecoration(
                              labelText: 'Latitude',
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: TextFormField(
                            controller: _lng,
                            inputFormatters: decimal,
                            validator: _validLng,
                            decoration: const InputDecoration(
                              labelText: 'Longitude',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Tap the map to place the store.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      controller: _radius,
                      inputFormatters: decimal,
                      validator: _validRadius,
                      decoration: const InputDecoration(
                        labelText: 'Radius (km)',
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Active'),
                      subtitle: const Text(
                        'An inactive zone keeps its settings but serves nobody',
                      ),
                      value: _active,
                      onChanged: (value) => setState(() => _active = value),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: Text(_saving ? 'Saving…' : 'Save Zone'),
                    ),
                  ],
                ),
              ),
            );
            final table = Panel(
              title: 'All Zones',
              child: AdminTable(
                columns: const [
                  'Zone Name',
                  'Store',
                  'Centre (Lat, Lng)',
                  'Radius',
                  'Status',
                  'Action',
                ],
                empty: 'No zones yet. Nobody can order until there is one.',
                rows: [
                  for (final zone in zones)
                    DataRow(
                      cells: [
                        DataCell(Text(zone.name)),
                        DataCell(Text(zone.storeId)),
                        DataCell(
                          Text(
                            '${zone.centerLat.toStringAsFixed(4)}, '
                            '${zone.centerLng.toStringAsFixed(4)}',
                          ),
                        ),
                        DataCell(Text('${_show(zone.radiusKm)} km')),
                        DataCell(
                          zone.active
                              ? const StatusChip(
                                  'Active',
                                  color: AppColors.success,
                                )
                              : const StatusChip('Inactive'),
                        ),
                        DataCell(
                          TextButton(
                            onPressed: () => _edit(zone),
                            child: const Text('Edit'),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            );

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) => constraints.maxWidth < 860
                      ? Column(
                          children: [
                            map,
                            const SizedBox(height: AppSpacing.lg),
                            form,
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 3, child: map),
                            const SizedBox(width: AppSpacing.lg),
                            Expanded(flex: 2, child: form),
                          ],
                        ),
                ),
                const SizedBox(height: AppSpacing.lg),
                table,
                const SizedBox(height: AppSpacing.md),
                Text(
                  'An address can be served only if it falls inside at least '
                  'one active zone. Zones may overlap; the nearest store '
                  'fulfils the order.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
