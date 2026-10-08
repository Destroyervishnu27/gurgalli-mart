import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:theMart_shared/the_mart_shared.dart';

import '../../providers.dart';
import '../../widgets/admin_page.dart';
import 'order_labels.dart';

/// Opens one order: what is in it, where it goes, and what the store can
/// do with it next.
Future<void> showOrderDialog(BuildContext context, String orderId) =>
    showDialog<void>(
      context: context,
      builder: (context) => _OrderDialog(orderId: orderId),
    );

class _OrderDialog extends ConsumerStatefulWidget {
  const _OrderDialog({required this.orderId});

  final String orderId;

  @override
  ConsumerState<_OrderDialog> createState() => _OrderDialogState();
}

class _OrderDialogState extends ConsumerState<_OrderDialog> {
  bool _busy = false;

  /// Runs one action on the order, showing why if the backend refuses.
  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      showMessage(ref, done);
    } catch (error) {
      showMessage(ref, adminErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _assign(OrderModel order) async {
    final partners =
        ref.read(partnersProvider).value ?? const <DeliveryPartnerModel>[];
    final chosen = await showDialog<DeliveryPartnerModel>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Choose a delivery partner'),
        children: [
          for (final partner in partners)
            if (partner.isApproved && partner.id != order.deliveryPartnerId)
              SimpleDialogOption(
                onPressed: partner.activeDeliveryId == null
                    ? () => Navigator.of(context).pop(partner)
                    : null,
                child: ListTile(
                  enabled: partner.activeDeliveryId == null,
                  contentPadding: EdgeInsets.zero,
                  title: Text(partner.name),
                  subtitle: Text(
                    partner.activeDeliveryId != null
                        ? 'Busy with another order'
                        : (partner.isOnline ? 'On duty' : 'Off duty'),
                  ),
                ),
              ),
          if (!partners.any(
            (partner) =>
                partner.isApproved && partner.id != order.deliveryPartnerId,
          ))
            const Padding(
              padding: EdgeInsets.all(AppSpacing.xl),
              child: Text('No approved delivery partners yet.'),
            ),
        ],
      ),
    );
    if (chosen == null) return;
    await _run(
      () => ref
          .read(adminServiceProvider)
          .assignDelivery(orderId: order.id, partnerId: chosen.id),
      'Offered to ${chosen.name}.',
    );
  }

  /// Asks for the buyer's pickup code and hands the order over.
  Future<void> _collect(OrderModel order) async {
    final controller = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Pickup code'),
        content: SizedBox(
          width: 320,
          child: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            maxLength: 4,
            onSubmitted: (value) => Navigator.of(context).pop(value.trim()),
            decoration: InputDecoration(
              labelText: '4-digit code from the customer',
              helperText:
                  'Collect ${formatPrice(order.totals.grandTotal)} in cash first',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Hand Over'),
          ),
        ],
      ),
    );
    if (code == null || code.isEmpty) return;
    await _run(
      () => ref.read(adminServiceProvider).completePickup(order.id, code: code),
      'Order collected.',
    );
  }

  Future<void> _cancel(OrderModel order) async {
    final reason = await askForReason(
      context,
      title: 'Cancel order ${orderReference(order.id)}?',
      hint: 'Reason, shown to the customer',
      confirmLabel: 'Cancel order',
    );
    if (reason == null) return;
    await _run(
      () =>
          ref.read(adminServiceProvider).cancelOrder(order.id, reason: reason),
      'Order cancelled. Its stock is back on the shelf.',
    );
  }

  Future<void> _refund(OrderModel order) async {
    final reason = await askForReason(
      context,
      title: 'Refund order ${orderReference(order.id)}?',
      hint: 'Reason for the refund',
      confirmLabel: 'Refund ${formatPrice(order.totals.grandTotal)}',
    );
    if (reason == null) return;
    await _run(
      () =>
          ref.read(adminServiceProvider).refundOrder(order.id, reason: reason),
      'Order refunded.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final orders = ref.watch(ordersProvider).value ?? const <OrderModel>[];
    final order = orders.where((o) => o.id == widget.orderId).firstOrNull;
    if (order == null) {
      return const AlertDialog(
        content: Text('This order is no longer listed.'),
      );
    }
    final users = ref.watch(usersProvider).value ?? const <UserModel>[];
    final buyer = users.where((u) => u.uid == order.userId).firstOrNull;
    final partners =
        ref.watch(partnersProvider).value ?? const <DeliveryPartnerModel>[];
    final partner = partners
        .where((p) => p.id == order.deliveryPartnerId)
        .firstOrNull;
    final pickup = order.fulfilmentType == FulfilmentType.pickupPoint;
    final address = order.address;
    final beforeDispatch =
        order.status == OrderStatus.confirmed ||
        order.status == OrderStatus.packed;
    final orderRepository = ref.read(orderRepositoryProvider);

    return AlertDialog(
      title: Row(
        children: [
          Expanded(child: Text('Order ${orderReference(order.id)}')),
          StatusChip(
            orderStatusLabel(order),
            color: orderStatusColor(order.status),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${buyerLabel(buyer)} • ${orderTypeLabel(order)}'
                '${buyer == null ? '' : ' • ${buyer.phone}'}',
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                pickup
                    ? 'Pickup from the store'
                    : [
                            address?.line1,
                            address?.line2,
                            address?.landmark,
                            address?.city,
                            address?.pincode,
                          ]
                          .whereType<String>()
                          .where((p) => p.isNotEmpty)
                          .join(', '),
                style: textTheme.bodySmall,
              ),
              if (!pickup) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Delivery partner: ${partner?.name ?? 'Unassigned'}',
                  style: textTheme.bodySmall,
                ),
              ],
              if ((order.cancelMessage ?? '').isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Reason: ${order.cancelMessage}',
                  style: textTheme.bodySmall?.copyWith(color: AppColors.error),
                ),
              ],
              const Divider(height: AppSpacing.xl),
              for (final item in order.items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Expanded(child: Text('${item.qty} × ${item.name}')),
                      Text(formatPrice(item.unitPrice * item.qty)),
                    ],
                  ),
                ),
              const Divider(height: AppSpacing.xl),
              _Line('Item total', order.totals.itemTotal),
              if (order.totals.discount > 0)
                _Line(
                  'Coupon ${order.couponCode ?? ''}',
                  -order.totals.discount,
                ),
              if (order.totals.deliveryFee > 0)
                _Line('Delivery fee', order.totals.deliveryFee),
              if (order.totals.handlingFee > 0)
                _Line('Handling fee', order.totals.handlingFee),
              _Line(
                'Total (Cash on Delivery)',
                order.totals.grandTotal,
                bold: true,
              ),
              const SizedBox(height: AppSpacing.lg),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  if (order.status == OrderStatus.confirmed)
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () => _run(
                              () => orderRepository.markPacked(order.id),
                              'Marked as packed.',
                            ),
                      child: const Text('Mark Packed'),
                    ),
                  if (!pickup && beforeDispatch)
                    OutlinedButton(
                      onPressed: _busy ? null : () => _assign(order),
                      child: Text(
                        partner == null ? 'Assign Partner' : 'Reassign Partner',
                      ),
                    ),
                  if (pickup && order.status == OrderStatus.packed)
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () => _run(
                              () =>
                                  orderRepository.markReadyToCollect(order.id),
                              'The customer can see it is ready.',
                            ),
                      child: const Text('Ready to Collect'),
                    ),
                  if (pickup && order.isActive)
                    OutlinedButton(
                      onPressed: _busy ? null : () => _collect(order),
                      child: const Text('Hand Over'),
                    ),
                  if (order.isActive)
                    OutlinedButton(
                      onPressed: _busy ? null : () => _cancel(order),
                      child: const Text('Cancel Order'),
                    ),
                  if (order.status == OrderStatus.delivered)
                    OutlinedButton(
                      onPressed: _busy ? null : () => _refund(order),
                      child: const Text('Refund'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.amount, {this.bold = false});

  final String label;
  final double amount;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = bold
        ? Theme.of(context).textTheme.titleSmall
        : Theme.of(context).textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(
            amount < 0 ? '− ${formatPrice(-amount)}' : formatPrice(amount),
            style: style,
          ),
        ],
      ),
    );
  }
}
