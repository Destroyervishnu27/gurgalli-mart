import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../checkout/bill_summary.dart';
import '../../checkout/checkout_controller.dart';
import '../../checkout/slots.dart';
import '../../providers.dart';
import '../../router.dart';

/// Checkout (Requirements doc, wireframe 11): where the order goes, how it
/// is paid, and the bill. Version 1 takes Cash on Delivery only, so that is
/// the single payment method shown.
class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  bool _placing = false;

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _placeOrder() async {
    setState(() => _placing = true);
    try {
      final result = await ref.read(orderPlacerProvider).place();
      if (!mounted) return;
      switch (result) {
        case OrderConfirmed(:final order):
          context.go(Routes.orderConfirmed(order.id));
        case OrderRejected(:final message):
          _showMessage(message);
        case OrderPending():
          _showMessage(
            'Your order is taking longer than usual to confirm. '
            'Check Orders in a moment.',
          );
          context.go(Routes.orders);
      }
    } catch (_) {
      _showMessage('We could not place your order. Please try again.');
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final session = ref.watch(sessionProvider);
    final choice = ref.watch(checkoutChoiceProvider);
    final bill = ref.watch(billPreviewProvider);
    final cartView = ref.watch(cartViewProvider);
    final pickupZone = ref.watch(pickupZoneProvider).value;
    final now = ref.watch(clockProvider)();
    final homeDelivery = choice.fulfilment == FulfilmentType.homeDelivery;
    final address = session.deliveryAddress;
    final slot = choice.slot;

    Widget heading(String text, {Widget? action}) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.xs),
      child: Row(
        children: [
          Expanded(child: Text(text, style: textTheme.titleMedium)),
          ?action,
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(AppSpacing.lg),
        child: AppButton(
          label: 'Place Order · ${formatPrice(bill.toPay)}',
          expand: true,
          isLoading: _placing,
          onPressed: cartView.canCheckout ? _placeOrder : null,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        children: [
          if (homeDelivery) ...[
            heading(
              'Delivery Address',
              action: TextButton(
                onPressed: _placing ? null : session.changeDeliveryAddress,
                child: const Text('Change'),
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.location_on_outlined),
                title: Text(address?.label ?? ''),
                subtitle: Text(
                  address == null
                      ? ''
                      : [
                          address.line1,
                          if ((address.line2 ?? '').isNotEmpty) address.line2!,
                          address.city,
                          address.pincode,
                        ].join(', '),
                ),
              ),
            ),
          ] else ...[
            heading('Pickup Point'),
            Card(
              child: ListTile(
                leading: const Icon(Icons.storefront_outlined),
                title: Text(pickupZone?.name ?? ''),
                subtitle: Text(pickupZone?.storeAddress ?? ''),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Card(
            child: ListTile(
              title: const Text('Fulfilment'),
              subtitle: Text(
                '${homeDelivery ? 'Home Delivery' : 'Pickup Point'} • '
                '${slot == null ? 'As soon as possible' : slotLabel(slot, now)}',
              ),
            ),
          ),
          heading('Payment Method'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.payments_outlined),
              title: const Text('Cash on Delivery'),
              subtitle: Text(
                homeDelivery
                    ? 'Pay in cash when your order arrives'
                    : 'Pay in cash when you collect your order',
              ),
              trailing: const Icon(
                Icons.check_circle,
                color: AppColors.primary,
              ),
            ),
          ),
          heading('Bill Details'),
          BillSummary(
            itemTotal: bill.itemTotal,
            discount: bill.discount,
            couponCode: choice.coupon?.code,
            deliveryFee: bill.deliveryFee,
            handlingFee: bill.handlingFee,
            toPay: bill.toPay,
            showDeliveryFee: homeDelivery,
          ),
        ],
      ),
    );
  }
}
