import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:theMart_shared/the_mart_shared.dart';

import '../../catalogue/product_tile.dart';
import '../../checkout/bill_summary.dart';
import '../../checkout/slots.dart';
import '../../providers.dart';
import '../../router.dart';

/// One order, live. Everything on this screen comes from the order the
/// server confirmed, including the bill.
final orderProvider = StreamProvider.family<OrderModel?, String>(
  (ref, orderId) => ref.watch(orderRepositoryProvider).watch(orderId),
);

/// A short reference the shopper can quote, e.g. "#4F9K2A".
String orderReference(String orderId) {
  final tail = orderId.length <= 6
      ? orderId
      : orderId.substring(orderId.length - 6);
  return '#${tail.toUpperCase()}';
}

/// Order Confirmed: shown once the server has accepted and priced the order.
class OrderConfirmedScreen extends ConsumerWidget {
  const OrderConfirmedScreen({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(orderProvider(orderId));

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: order.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => const CatalogueMessage(
            icon: Icons.cloud_off_outlined,
            text: 'We could not load your order. It is saved under Orders.',
          ),
          data: (order) => order == null
              ? const CatalogueMessage(
                  icon: Icons.search_off,
                  text: 'We could not find that order.',
                )
              : _Confirmation(order: order),
        ),
      ),
    );
  }
}

class _Confirmation extends ConsumerWidget {
  const _Confirmation({required this.order});

  final OrderModel order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final now = ref.watch(clockProvider)();
    final homeDelivery = order.fulfilmentType == FulfilmentType.homeDelivery;
    final slot = order.slot;
    final totals = order.totals;
    final itemCount = order.items.fold(0, (total, item) => total + item.qty);

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      children: [
        const SizedBox(height: AppSpacing.lg),
        const Icon(Icons.check_circle, size: 80, color: AppColors.success),
        const SizedBox(height: AppSpacing.lg),
        Text(
          'Order confirmed',
          textAlign: TextAlign.center,
          style: textTheme.headlineMedium,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Order ${orderReference(order.id)} • '
          '$itemCount ${itemCount == 1 ? 'item' : 'items'}',
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.xl),
        Card(
          child: ListTile(
            leading: Icon(
              homeDelivery
                  ? Icons.delivery_dining_outlined
                  : Icons.storefront_outlined,
            ),
            title: Text(homeDelivery ? 'Home Delivery' : 'Pickup Point'),
            subtitle: Text(
              slot == null ? 'Arriving in 10–30 minutes' : slotLabel(slot, now),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Card(
          child: ListTile(
            leading: const Icon(Icons.payments_outlined),
            title: const Text('Cash on Delivery'),
            subtitle: Text(
              'Keep ${formatPrice(totals.grandTotal)} ready to pay in cash',
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        BillSummary(
          itemTotal: totals.itemTotal,
          deliveryFee: totals.deliveryFee,
          handlingFee: totals.handlingFee,
          toPay: totals.grandTotal,
          totalLabel: 'Total',
          showDeliveryFee: homeDelivery,
        ),
        const SizedBox(height: AppSpacing.xl),
        AppButton(
          label: 'View my orders',
          expand: true,
          onPressed: () => context.go(Routes.orders),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppButton(
          label: 'Continue shopping',
          variant: AppButtonVariant.secondary,
          expand: true,
          onPressed: () => context.go(Routes.home),
        ),
      ],
    );
  }
}
