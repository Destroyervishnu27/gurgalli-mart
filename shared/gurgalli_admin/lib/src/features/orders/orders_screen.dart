import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../providers.dart';
import '../../widgets/admin_page.dart';
import 'order_dialog.dart';
import 'order_labels.dart';

enum _Filter {
  all('All'),
  fresh('New'),
  packed('Packed'),
  out('Out for Delivery'),
  delivered('Delivered'),
  closed('Cancelled');

  const _Filter(this.label);

  final String label;

  bool matches(OrderModel order) => switch (this) {
    _Filter.all => true,
    _Filter.fresh => order.status == OrderStatus.confirmed,
    _Filter.packed => order.status == OrderStatus.packed,
    _Filter.out => order.status == OrderStatus.outForDelivery,
    _Filter.delivered => order.status == OrderStatus.delivered,
    _Filter.closed =>
      order.status == OrderStatus.cancelled ||
          order.status == OrderStatus.refunded,
  };
}

/// Order Management (Requirements doc, Admin wireframe 6): every order,
/// filtered by where it has got to. Choosing one opens what can be done
/// with it.
class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  _Filter _filter = _Filter.all;

  @override
  Widget build(BuildContext context) {
    final users = ref.watch(usersProvider).value ?? const <UserModel>[];
    final partners =
        ref.watch(partnersProvider).value ?? const <DeliveryPartnerModel>[];
    final buyers = {for (final user in users) user.uid: user};
    final partnerNames = {
      for (final partner in partners) partner.id: partner.name,
    };

    return AdminPage(
      title: 'Order Management',
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final filter in _Filter.values)
              ChoiceChip(
                label: Text(filter.label),
                selected: _filter == filter,
                onSelected: (_) => setState(() => _filter = filter),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        AsyncPanel<List<OrderModel>>(
          value: ref.watch(ordersProvider),
          builder: (orders) => Panel(
            child: AdminTable(
              columns: const [
                'Order',
                'Customer',
                'Type',
                'Partner',
                'Amount',
                'Status',
              ],
              empty: 'No orders here.',
              rows: [
                for (final order in orders)
                  // An order still being priced by the server is not shown.
                  if (order.status != OrderStatus.placed &&
                      _filter.matches(order))
                    DataRow(
                      onSelectChanged: (_) =>
                          showOrderDialog(context, order.id),
                      cells: [
                        DataCell(Text(orderReference(order.id))),
                        DataCell(Text(buyerLabel(buyers[order.userId]))),
                        DataCell(Text(orderTypeLabel(order))),
                        DataCell(
                          Text(
                            order.fulfilmentType == FulfilmentType.pickupPoint
                                ? 'Pickup'
                                : (partnerNames[order.deliveryPartnerId] ??
                                      'Unassigned'),
                          ),
                        ),
                        DataCell(Text(formatPrice(order.totals.grandTotal))),
                        DataCell(
                          StatusChip(
                            orderStatusLabel(order),
                            color: orderStatusColor(context, order.status),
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
