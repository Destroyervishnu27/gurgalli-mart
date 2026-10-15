import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../location/location_service.dart';

/// Asks for the details a pin on the map cannot give (house number,
/// landmark, a label) and returns the finished address, or null if the
/// shopper closes the sheet.
Future<AddressModel?> showAddressDetailsSheet(
  BuildContext context, {
  required MapPoint point,
  required PlaceDescription? place,
}) {
  return showModalBottomSheet<AddressModel>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.surface,
    builder: (context) => _AddressDetailsSheet(point: point, place: place),
  );
}

class _AddressDetailsSheet extends StatefulWidget {
  const _AddressDetailsSheet({required this.point, required this.place});

  final MapPoint point;
  final PlaceDescription? place;

  @override
  State<_AddressDetailsSheet> createState() => _AddressDetailsSheetState();
}

class _AddressDetailsSheetState extends State<_AddressDetailsSheet> {
  static const _labels = ['Home', 'Work', 'Other'];

  final _formKey = GlobalKey<FormState>();
  final _houseController = TextEditingController();
  final _landmarkController = TextEditingController();
  late final _areaController = TextEditingController(text: widget.place?.area);
  late final _cityController = TextEditingController(text: widget.place?.city);
  late final _pincodeController = TextEditingController(
    text: widget.place?.pincode,
  );
  String _label = _labels.first;

  @override
  void dispose() {
    _houseController.dispose();
    _landmarkController.dispose();
    _areaController.dispose();
    _cityController.dispose();
    _pincodeController.dispose();
    super.dispose();
  }

  static String? _required(String? value) =>
      (value ?? '').trim().isEmpty ? 'Required' : null;

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final landmark = _landmarkController.text.trim();
    Navigator.of(context).pop(
      AddressModel(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        label: _label,
        line1: _houseController.text.trim(),
        line2: _areaController.text.trim(),
        landmark: landmark.isEmpty ? null : landmark,
        city: _cityController.text.trim(),
        pincode: _pincodeController.text.trim(),
        lat: widget.point.lat,
        lng: widget.point.lng,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      // Keeps the form above the keyboard.
      padding: EdgeInsets.only(
        left: AppSpacing.xl,
        right: AppSpacing.xl,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.xl,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Complete your address', style: textTheme.titleLarge),
              const SizedBox(height: AppSpacing.lg),
              TextFormField(
                controller: _houseController,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                validator: _required,
                decoration: const InputDecoration(
                  labelText: 'House / flat / building',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _areaController,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                validator: _required,
                decoration: const InputDecoration(labelText: 'Area / street'),
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _landmarkController,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Landmark (optional)',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _cityController,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      validator: _required,
                      decoration: const InputDecoration(labelText: 'City'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: TextFormField(
                      controller: _pincodeController,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      validator: (value) =>
                          (value ?? '').length == 6 ? null : 'Enter 6 digits',
                      decoration: const InputDecoration(labelText: 'Pincode'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Save as', style: textTheme.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  for (final label in _labels)
                    ChoiceChip(
                      label: Text(label),
                      selected: _label == label,
                      onSelected: (_) => setState(() => _label = label),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              AppButton(label: 'Save address', expand: true, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}
