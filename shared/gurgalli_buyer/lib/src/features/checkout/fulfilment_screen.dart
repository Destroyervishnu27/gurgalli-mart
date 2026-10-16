import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../checkout/checkout_controller.dart';
import '../../checkout/slots.dart';
import '../../providers.dart';
import '../../router.dart';

/// Choose Fulfilment (Requirements doc, wireframe 10): Home Delivery or a
/// free Pickup Point, and a time slot. This is the DMart Ready pattern.
class FulfilmentScreen extends ConsumerStatefulWidget {
  const FulfilmentScreen({super.key});

  @override
  ConsumerState<FulfilmentScreen> createState() => _FulfilmentScreenState();
}

class _FulfilmentScreenState extends ConsumerState<FulfilmentScreen> {
  late FulfilmentType _fulfilment;
  OrderSlot? _slot;

  @override
  void initState() {
    super.initState();
    final choice = ref.read(checkoutChoiceProvider);
    _fulfilment = choice.fulfilment;
    _slot = choice.slot;
  }

  static bool _sameSlot(OrderSlot? a, OrderSlot? b) =>
      a?.start == b?.start && a?.end == b?.end;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final settings =
        ref.watch(checkoutSettingsProvider).value ?? const CheckoutSettings();
    final pickupZone = ref.watch(pickupZoneProvider).value;
    final now = ref.watch(clockProvider)();
    final slots = upcomingSlots(now, settings);
    final homeDelivery = _fulfilment == FulfilmentType.homeDelivery;

    // Pickup needs a time, so it falls back to the first slot; Home
    // Delivery may instead be "as soon as possible" (no slot).
    final chosenSlot = slots.any((slot) => _sameSlot(slot, _slot))
        ? _slot
        : (homeDelivery || slots.isEmpty ? null : slots.first);
    final canContinue = homeDelivery || chosenSlot != null;

    return Scaffold(
      appBar: AppBar(title: const Text('How do you want it?')),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(AppSpacing.lg),
        child: AppButton(
          label: 'Continue to Checkout',
          expand: true,
          onPressed: canContinue
              ? () {
                  ref
                      .read(checkoutChoiceProvider.notifier)
                      .choose(_fulfilment, chosenSlot);
                  context.push(Routes.checkout);
                }
              : null,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          _OptionCard(
            title: 'HOME DELIVERY',
            description: settings.deliveryFee > 0
                ? 'Delivered to your door — '
                      '${formatPrice(settings.deliveryFee)} delivery fee'
                : 'Delivered to your door — free delivery',
            badge: homeDelivery ? 'SELECTED' : null,
            selected: homeDelivery,
            onTap: () =>
                setState(() => _fulfilment = FulfilmentType.homeDelivery),
          ),
          const SizedBox(height: AppSpacing.md),
          _OptionCard(
            title: 'PICKUP POINT',
            description: pickupZone == null
                ? 'Pickup is not available for your area right now'
                : 'Collect yourself — no delivery charge\n'
                      '${pickupZone.storeAddress ?? pickupZone.name}',
            badge: homeDelivery ? 'FREE' : 'SELECTED',
            selected: !homeDelivery,
            onTap: pickupZone == null
                ? null
                : () =>
                      setState(() => _fulfilment = FulfilmentType.pickupPoint),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Select a Slot', style: textTheme.titleMedium),
          const Divider(),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              if (homeDelivery)
                ChoiceChip(
                  label: const Text('As soon as possible'),
                  selected: chosenSlot == null,
                  onSelected: (_) => setState(() => _slot = null),
                ),
              for (final slot in slots)
                ChoiceChip(
                  label: Text(slotLabel(slot, now)),
                  selected: _sameSlot(slot, chosenSlot),
                  onSelected: (_) => setState(() => _slot = slot),
                ),
            ],
          ),
          if (!homeDelivery && slots.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Text(
                'No pickup slots are available right now.',
                style: textTheme.bodySmall?.copyWith(color: AppColors.error),
              ),
            ),
          if ((settings.banner ?? '').isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(settings.banner!, style: textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({
    required this.title,
    required this.description,
    required this.badge,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String description;
  final String? badge;
  final bool selected;

  /// Null when the option cannot be chosen.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final color = selected ? context.brand.primary : AppColors.textPrimary;

    return Opacity(
      opacity: onTap == null ? 0.5 : 1,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(
              width: selected ? 2 : 1,
              color: selected ? context.brand.primary : AppColors.border,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: textTheme.titleMedium?.copyWith(color: color),
                    ),
                  ),
                  if (badge != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: selected ? context.brand.light : null,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusLg,
                        ),
                        border: Border.all(color: color),
                      ),
                      child: Text(
                        badge!,
                        style: textTheme.labelSmall?.copyWith(
                          color: color,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                description,
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
