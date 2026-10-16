import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../catalogue/product_tile.dart';
import '../../checkout/slots.dart';
import '../../orders/order_providers.dart';
import '../../providers.dart';
import '../../router.dart';

/// Order History: every order the shopper has placed, newest first.
class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Orders')),
      body: ListenableBuilder(
        listenable: session,
        builder: (context, _) {
          final uid = session.user?.uid;
          if (uid == null) return const SizedBox.shrink();
          return ref
              .watch(ordersForUserProvider(uid))
              .when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => const CatalogueMessage(
                  icon: Icons.cloud_off_outlined,
                  text: 'We could not load your orders.',
                ),
                data: (orders) => orders.isEmpty
                    ? const CatalogueMessage(
                        icon: Icons.receipt_long_outlined,
                        text: 'Your orders will appear here.',
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        itemCount: orders.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, index) =>
                            OrderSummaryCard(order: orders[index]),
                      ),
              );
        },
      ),
    );
  }
}

/// One order in a list: reference, when, what, how much, and its status.
/// Tapping it opens the order.
class OrderSummaryCard extends StatelessWidget {
  const OrderSummaryCard({super.key, required this.order, this.trailing});

  final OrderModel order;

  /// Shown under the status, e.g. a Reorder button.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final itemCount = order.items.fold(0, (total, item) => total + item.qty);
    final placedAt = order.createdAt;
    final names = order.items.map((item) => item.name).join(', ');

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(Routes.order(order.id)),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Order ${orderReference(order.id)}',
                      style: textTheme.titleSmall,
                    ),
                    if (placedAt != null)
                      Text(shortDateTime(placedAt), style: textTheme.bodySmall),
                    const SizedBox(height: AppSpacing.xs),
                    if (names.isNotEmpty)
                      Text(
                        names,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyMedium,
                      ),
                    Text(
                      '$itemCount ${itemCount == 1 ? 'item' : 'items'} • '
                      '${formatPrice(order.totals.grandTotal)}',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  OrderStatusChip(order: order),
                  ?trailing,
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class OrderStatusChip extends StatelessWidget {
  const OrderStatusChip({super.key, required this.order});

  final OrderModel order;

  @override
  Widget build(BuildContext context) {
    final color = switch (order.status) {
      OrderStatus.delivered => AppColors.success,
      OrderStatus.cancelled || OrderStatus.refunded => AppColors.textSecondary,
      _ => context.brand.primary,
    };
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
        orderStatusLabel(order),
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}
