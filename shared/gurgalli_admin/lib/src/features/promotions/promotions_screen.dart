import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../providers.dart';
import '../../widgets/admin_page.dart';

String _valueLabel(CouponModel coupon) => coupon.type == DiscountType.percent
    ? '${coupon.value.toStringAsFixed(coupon.value == coupon.value.roundToDouble() ? 0 : 1)}% off'
    : '${formatPrice(coupon.value)} off';

/// Promotions: the coupon codes shoppers can apply at the cart. The server
/// checks a coupon when the order is placed; this screen is where they are
/// created and switched on and off.
class PromotionsScreen extends ConsumerWidget {
  const PromotionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();

    Future<void> edit([CouponModel? coupon]) => showDialog<void>(
      context: context,
      builder: (context) => _CouponDialog(coupon: coupon),
    );

    return AdminPage(
      title: 'Promotions',
      actions: [
        FilledButton.icon(
          onPressed: edit,
          icon: const Icon(Icons.add),
          label: const Text('Add Coupon'),
        ),
      ],
      children: [
        AsyncPanel<List<CouponModel>>(
          value: ref.watch(couponsProvider),
          builder: (coupons) => Panel(
            title: 'Coupons',
            child: AdminTable(
              columns: const [
                'Code',
                'Discount',
                'Minimum order',
                'Used',
                'Status',
                '',
              ],
              empty: 'No coupons yet.',
              rows: [
                for (final coupon in coupons)
                  DataRow(
                    cells: [
                      DataCell(Text(coupon.code)),
                      DataCell(Text(_valueLabel(coupon))),
                      DataCell(
                        Text(
                          coupon.minOrderValue > 0
                              ? formatPrice(coupon.minOrderValue)
                              : 'None',
                        ),
                      ),
                      DataCell(
                        Text(
                          coupon.usageLimit == null
                              ? '${coupon.usedCount}'
                              : '${coupon.usedCount} of ${coupon.usageLimit}',
                        ),
                      ),
                      DataCell(
                        !coupon.active
                            ? const StatusChip('Off')
                            : coupon.isAvailableAt(now)
                            ? const StatusChip('Live', color: AppColors.success)
                            : const StatusChip(
                                'Not usable now',
                                color: AppColors.accent,
                              ),
                      ),
                      DataCell(
                        TextButton(
                          onPressed: () => edit(coupon),
                          child: const Text('Edit'),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CouponDialog extends ConsumerStatefulWidget {
  const _CouponDialog({this.coupon});

  /// Null to add a coupon.
  final CouponModel? coupon;

  @override
  ConsumerState<_CouponDialog> createState() => _CouponDialogState();
}

class _CouponDialogState extends ConsumerState<_CouponDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _code = TextEditingController(text: widget.coupon?.code);
  late final _description = TextEditingController(
    text: widget.coupon?.description,
  );
  late final _value = TextEditingController(text: _show(widget.coupon?.value));
  late final _minimum = TextEditingController(
    text: _show(widget.coupon?.minOrderValue),
  );
  late final _limit = TextEditingController(
    text: widget.coupon?.usageLimit?.toString() ?? '',
  );
  late DiscountType _type = widget.coupon?.type ?? DiscountType.fixed;
  late bool _active = widget.coupon?.active ?? true;
  bool _saving = false;
  String? _error;

  static String _show(double? value) => value == null || value == 0
      ? ''
      : (value == value.roundToDouble()
            ? value.toStringAsFixed(0)
            : value.toString());

  @override
  void dispose() {
    for (final controller in [_code, _description, _value, _minimum, _limit]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _validValue(String? text) {
    final value = double.tryParse((text ?? '').trim()) ?? 0;
    if (value <= 0) return 'Enter the discount';
    if (_type == DiscountType.percent && value > 100) {
      return 'A percentage cannot be over 100';
    }
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final code = _code.text.trim().toUpperCase();
    final existing = ref.read(couponsProvider).value ?? const <CouponModel>[];
    if (existing.any((c) => c.code == code && c.id != widget.coupon?.id)) {
      setState(() => _error = 'Another coupon already uses the code $code.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final previous = widget.coupon;
    try {
      await ref
          .read(couponRepositoryProvider)
          .save(
            CouponModel(
              id: previous?.id ?? '',
              code: code,
              description: _description.text.trim(),
              type: _type,
              value: double.parse(_value.text.trim()),
              minOrderValue: double.tryParse(_minimum.text.trim()) ?? 0,
              validFrom: previous?.validFrom,
              validTo: previous?.validTo,
              usageLimit: int.tryParse(_limit.text.trim()),
              usedCount: previous?.usedCount ?? 0,
              active: _active,
            ),
          );
      if (!mounted) return;
      showMessage(ref, 'Coupon $code saved.');
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'We could not save the coupon. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final money = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))];

    return AlertDialog(
      title: Text(widget.coupon == null ? 'Add Coupon' : 'Edit Coupon'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _code,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
                    LengthLimitingTextInputFormatter(20),
                  ],
                  validator: (value) => (value ?? '').trim().length < 3
                      ? 'At least 3 characters'
                      : null,
                  decoration: const InputDecoration(labelText: 'Code'),
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _description,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    hintText: '₹50 off orders above ₹300',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<DiscountType>(
                  isExpanded: true,
                  initialValue: _type,
                  decoration: const InputDecoration(labelText: 'Discount Type'),
                  items: const [
                    DropdownMenuItem(
                      value: DiscountType.fixed,
                      child: Text('Fixed (₹)'),
                    ),
                    DropdownMenuItem(
                      value: DiscountType.percent,
                      child: Text('Percent (%)'),
                    ),
                  ],
                  onChanged: (value) => setState(() => _type = value!),
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _value,
                  inputFormatters: money,
                  validator: _validValue,
                  decoration: const InputDecoration(
                    labelText: 'Discount Value',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _minimum,
                  inputFormatters: money,
                  decoration: const InputDecoration(
                    labelText: 'Minimum Order (₹)',
                    helperText: 'Leave empty for none',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _limit,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Usage Limit',
                    helperText:
                        'How many orders may use it; empty for no limit',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Switched on'),
                  value: _active,
                  onChanged: (value) => setState(() => _active = value),
                ),
                if (_error != null)
                  Text(
                    _error!,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.error),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Back'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save Coupon'),
        ),
      ],
    );
  }
}
