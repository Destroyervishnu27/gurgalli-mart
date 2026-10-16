import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../catalogue/product_tile.dart';
import '../../checkout/bill_summary.dart';
import '../../checkout/slots.dart';
import '../../location/location_service.dart';
import '../../orders/order_providers.dart';
import '../../providers.dart';
import 'rate_order_sheet.dart';

/// Order Tracking (Requirements doc, wireframe 12): where the order has got
/// to, who is bringing it, the handover code, and the bill. It updates live
/// as the order moves, and offers a rating once it is delivered.
class OrderDetailScreen extends ConsumerWidget {
  const OrderDetailScreen({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(orderProvider(orderId));

    return Scaffold(
      appBar: AppBar(title: Text('Order ${orderReference(orderId)}')),
      body: order.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const CatalogueMessage(
          icon: Icons.cloud_off_outlined,
          text: 'We could not load this order.',
        ),
        data: (order) => order == null
            ? const CatalogueMessage(
                icon: Icons.search_off,
                text: 'We could not find that order.',
              )
            : _OrderDetails(order: order),
      ),
    );
  }
}

class _OrderDetails extends ConsumerWidget {
  const _OrderDetails({required this.order});

  final OrderModel order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final now = ref.watch(clockProvider)();
    final homeDelivery = order.fulfilmentType == FulfilmentType.homeDelivery;
    final stopped =
        order.status == OrderStatus.cancelled ||
        order.status == OrderStatus.refunded;
    final address = order.address;
    final deliveryId = order.deliveryId;
    // An offer the partner has not answered yet may still go to someone
    // else, so the partner is shown only once they have accepted.
    final offer = deliveryId == null
        ? null
        : ref.watch(deliveryProvider(deliveryId)).value;
    final delivery = offer == null || offer.status == DeliveryStatus.assigned
        ? null
        : offer;
    final handoverCode = order.isActive
        ? ref.watch(handoverCodeProvider(order.id)).value
        : null;
    final partnerLocation = delivery?.currentLocation;
    final totals = order.totals;

    final String headline;
    if (stopped || order.status == OrderStatus.delivered) {
      headline = orderStatusLabel(order);
    } else if (order.status == OrderStatus.outForDelivery) {
      headline = orderStatusLabel(order);
    } else if (order.slot != null) {
      headline =
          '${homeDelivery ? 'Arriving' : 'Collect'} '
          '${slotLabel(order.slot!, now)}';
    } else {
      headline = 'Arriving in 10–30 minutes';
    }

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        if (homeDelivery && order.isActive && address != null) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            child: SizedBox(
              height: 220,
              child: ref.watch(trackingMapBuilderProvider)(
                destination: MapPoint(address.lat, address.lng),
                partner: partnerLocation == null
                    ? null
                    : MapPoint(
                        partnerLocation.latitude,
                        partnerLocation.longitude,
                      ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: Chip(
            label: Text(headline),
            visualDensity: VisualDensity.compact,
          ),
        ),
        if (stopped) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            order.cancelMessage ??
                (order.status == OrderStatus.refunded
                    ? 'This order was refunded.'
                    : 'This order was cancelled.'),
            style: textTheme.bodyMedium,
          ),
        ] else ...[
          const SizedBox(height: AppSpacing.lg),
          _ProgressSteps(order: order),
        ],
        if (handoverCode != null) ...[
          const SizedBox(height: AppSpacing.lg),
          Card(
            child: ListTile(
              leading: const Icon(Icons.pin_outlined),
              title: Text(
                homeDelivery
                    ? 'Give this code to the delivery partner'
                    : 'Show this code when you collect',
              ),
              trailing: Text(
                handoverCode,
                style: textTheme.titleLarge?.copyWith(letterSpacing: 4),
              ),
            ),
          ),
        ],
        if (delivery != null && order.isActive) ...[
          const SizedBox(height: AppSpacing.sm),
          _PartnerCard(delivery: delivery),
        ],
        if (order.status == OrderStatus.delivered) ...[
          const SizedBox(height: AppSpacing.lg),
          _RatingSection(order: order),
        ],
        const SizedBox(height: AppSpacing.lg),
        Text('Items', style: textTheme.titleMedium),
        const Divider(),
        for (final item in order.items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${item.qty} × ${item.name}',
                    style: textTheme.bodyMedium,
                  ),
                ),
                Text(
                  formatPrice(item.unitPrice * item.qty),
                  style: textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        BillSummary(
          itemTotal: totals.itemTotal,
          discount: totals.discount,
          couponCode: order.couponCode,
          deliveryFee: totals.deliveryFee,
          handlingFee: totals.handlingFee,
          toPay: totals.grandTotal,
          totalLabel: 'Total (Cash on Delivery)',
          showDeliveryFee: homeDelivery,
        ),
        if (address != null) ...[
          const SizedBox(height: AppSpacing.md),
          Card(
            child: ListTile(
              leading: const Icon(Icons.location_on_outlined),
              title: Text(address.label),
              subtitle: Text(
                [
                  address.line1,
                  if ((address.line2 ?? '').isNotEmpty) address.line2!,
                  address.city,
                  address.pincode,
                ].join(', '),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Placed, Packed, Out, Delivered: filled in up to where the order is.
class _ProgressSteps extends StatelessWidget {
  const _ProgressSteps({required this.order});

  final OrderModel order;

  @override
  Widget build(BuildContext context) {
    final pickup = order.fulfilmentType == FulfilmentType.pickupPoint;
    final labels = pickup
        ? const ['Placed', 'Packed', 'Ready', 'Collected']
        : const ['Placed', 'Packed', 'Out', 'Delivered'];
    final reached = switch (order.status) {
      OrderStatus.packed => 1,
      OrderStatus.outForDelivery => 2,
      OrderStatus.delivered => 3,
      _ => 0,
    };
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var step = 0; step < labels.length; step++) ...[
          if (step > 0)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 15),
                child: Divider(
                  thickness: 2,
                  color: step <= reached
                      ? context.brand.primary
                      : AppColors.border,
                ),
              ),
            ),
          Column(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: step <= reached ? context.brand.primary : null,
                  border: Border.all(
                    color: step <= reached
                        ? context.brand.primary
                        : AppColors.border,
                    width: 2,
                  ),
                ),
                child: step <= reached
                    ? const Icon(
                        Icons.check,
                        size: 18,
                        color: AppColors.textOnPrimary,
                      )
                    : null,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                labels[step],
                style: textTheme.labelSmall?.copyWith(
                  color: step <= reached
                      ? AppColors.textPrimary
                      : AppColors.textSecondary,
                  fontWeight: step == reached ? FontWeight.w700 : null,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _PartnerCard extends ConsumerWidget {
  const _PartnerCard({required this.delivery});

  final DeliveryModel delivery;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = delivery.partnerName.isEmpty
        ? 'Your delivery partner'
        : delivery.partnerName;

    return Card(
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.person)),
        title: Text(name),
        subtitle: const Text('Delivery partner'),
        trailing: delivery.partnerPhone.isEmpty
            ? null
            : OutlinedButton(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  final opened = await ref.read(dialerProvider)(
                    delivery.partnerPhone,
                  );
                  if (!opened) {
                    messenger.showSnackBar(
                      SnackBar(content: Text('Call ${delivery.partnerPhone}')),
                    );
                  }
                },
                child: const Text('CALL'),
              ),
      ),
    );
  }
}

/// The rating the shopper gave, or the button to give one.
class _RatingSection extends ConsumerWidget {
  const _RatingSection({required this.order});

  final OrderModel order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rating = order.rating;
    if (rating == null) {
      return AppButton(
        label: 'Rate this order',
        icon: Icons.star_outline,
        variant: AppButtonVariant.secondary,
        expand: true,
        onPressed: () => showRateOrderSheet(context, orderId: order.id),
      );
    }
    return Card(
      child: ListTile(
        title: const Text('Your rating'),
        subtitle: rating.comment.isEmpty ? null : Text(rating.comment),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var star = 1; star <= 5; star++)
              Icon(
                star <= rating.stars ? Icons.star : Icons.star_border,
                size: 20,
                color: AppColors.accent,
              ),
          ],
        ),
      ),
    );
  }
}
