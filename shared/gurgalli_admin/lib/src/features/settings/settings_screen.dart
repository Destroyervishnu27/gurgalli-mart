import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../providers.dart';
import '../../widgets/admin_page.dart';

/// Settings: the fees buyers pay, the hours slots are offered, what
/// delivery partners earn, and the number the apps offer for help. The
/// server reads the same values when it prices an order or a delivery.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final checkout = ref.watch(checkoutSettingsProvider);
    final pay = ref.watch(partnerPayProvider);
    final support = ref.watch(supportPhoneProvider);

    if (checkout.isLoading || pay.isLoading || support.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    return _SettingsForm(
      checkout: checkout.value ?? const CheckoutSettings(),
      pay: pay.value ?? (basePay: 25, perKmPay: 5),
      supportPhone: support.value ?? '',
    );
  }
}

class _SettingsForm extends ConsumerStatefulWidget {
  const _SettingsForm({
    required this.checkout,
    required this.pay,
    required this.supportPhone,
  });

  final CheckoutSettings checkout;
  final ({double basePay, double perKmPay}) pay;
  final String supportPhone;

  @override
  ConsumerState<_SettingsForm> createState() => _SettingsFormState();
}

class _SettingsFormState extends ConsumerState<_SettingsForm> {
  final _formKey = GlobalKey<FormState>();
  late final _deliveryFee = _field(widget.checkout.deliveryFee);
  late final _handlingFee = _field(widget.checkout.handlingFee);
  late final _slotStart = _field(widget.checkout.slotStartHour.toDouble());
  late final _slotEnd = _field(widget.checkout.slotEndHour.toDouble());
  late final _slotHours = _field(widget.checkout.slotHours.toDouble());
  late final _basePay = _field(widget.pay.basePay);
  late final _perKmPay = _field(widget.pay.perKmPay);
  late final _supportPhone = TextEditingController(text: widget.supportPhone);
  bool _saving = false;

  static TextEditingController _field(double value) => TextEditingController(
    text: value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toString(),
  );

  @override
  void dispose() {
    for (final controller in [
      _deliveryFee,
      _handlingFee,
      _slotStart,
      _slotEnd,
      _slotHours,
      _basePay,
      _perKmPay,
      _supportPhone,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  static double _number(TextEditingController controller) =>
      double.tryParse(controller.text.trim()) ?? 0;

  String? _validHours(String? _) {
    final start = _number(_slotStart), end = _number(_slotEnd);
    final length = _number(_slotHours);
    if (start < 0 || end > 24 || start >= end) {
      return 'Hours run from 0 to 24, start before end';
    }
    if (length < 1 || length > end - start) return 'Check the slot length';
    return null;
  }

  static String? _validPhone(String? value) {
    final phone = (value ?? '').trim();
    return phone.isEmpty || RegExp(r'^\+?[0-9 ]{8,15}$').hasMatch(phone)
        ? null
        : 'Enter a phone number, or leave it empty';
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final settings = ref.read(settingsRepositoryProvider);
    try {
      await settings.saveCheckout(
        CheckoutSettings(
          deliveryFee: _number(_deliveryFee),
          handlingFee: _number(_handlingFee),
          slotStartHour: _number(_slotStart).round(),
          slotEndHour: _number(_slotEnd).round(),
          slotHours: _number(_slotHours).round(),
          banner: widget.checkout.banner,
        ),
      );
      await settings.savePartnerPay(
        basePay: _number(_basePay),
        perKmPay: _number(_perKmPay),
      );
      await settings.saveSupportPhone(_supportPhone.text);
      showMessage(ref, 'Settings saved.');
    } catch (_) {
      showMessage(ref, 'We could not save the settings. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final money = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))];
    final hours = [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(2),
    ];

    Widget row(List<Widget> fields) => Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.md,
      children: [
        for (final field in fields) SizedBox(width: 220, child: field),
      ],
    );

    return Form(
      key: _formKey,
      child: AdminPage(
        title: 'Settings',
        actions: [
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Save Settings'),
          ),
        ],
        children: [
          Panel(
            title: 'Checkout Fees',
            child: row([
              TextFormField(
                controller: _deliveryFee,
                inputFormatters: money,
                decoration: const InputDecoration(
                  labelText: 'Delivery Fee (₹)',
                  helperText: 'Home Delivery orders only',
                ),
              ),
              TextFormField(
                controller: _handlingFee,
                inputFormatters: money,
                decoration: const InputDecoration(
                  labelText: 'Handling Fee (₹)',
                  helperText: 'Every order',
                ),
              ),
            ]),
          ),
          const SizedBox(height: AppSpacing.lg),
          Panel(
            title: 'Delivery and Pickup Slots',
            child: row([
              TextFormField(
                controller: _slotStart,
                inputFormatters: hours,
                validator: _validHours,
                decoration: const InputDecoration(
                  labelText: 'First Slot Starts (hour)',
                  helperText: '24-hour clock, e.g. 8',
                ),
              ),
              TextFormField(
                controller: _slotEnd,
                inputFormatters: hours,
                decoration: const InputDecoration(
                  labelText: 'Last Slot Ends (hour)',
                  helperText: 'e.g. 22 for 10 PM',
                ),
              ),
              TextFormField(
                controller: _slotHours,
                inputFormatters: hours,
                decoration: const InputDecoration(
                  labelText: 'Slot Length (hours)',
                ),
              ),
            ]),
          ),
          const SizedBox(height: AppSpacing.lg),
          Panel(
            title: 'Delivery Partner Pay',
            child: row([
              TextFormField(
                controller: _basePay,
                inputFormatters: money,
                decoration: const InputDecoration(
                  labelText: 'Per Delivery (₹)',
                ),
              ),
              TextFormField(
                controller: _perKmPay,
                inputFormatters: money,
                decoration: const InputDecoration(
                  labelText: 'Per Kilometre (₹)',
                  helperText: 'From the store to the buyer',
                ),
              ),
            ]),
          ),
          const SizedBox(height: AppSpacing.lg),
          Panel(
            title: 'Support',
            child: row([
              TextFormField(
                controller: _supportPhone,
                keyboardType: TextInputType.phone,
                validator: _validPhone,
                decoration: const InputDecoration(
                  labelText: 'Support Phone',
                  helperText: 'Empty hides "Contact Support"',
                ),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}
