import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../providers.dart';
import '../../widgets/admin_page.dart';
import '../orders/order_dialog.dart';
import '../orders/order_labels.dart';

/// Dashboard (Requirements doc, Admin wireframe 2): today's numbers and the
/// orders that still need doing, live.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(ordersProvider);
    final users = ref.watch(usersProvider).value ?? const <UserModel>[];
    final partners =
        ref.watch(partnersProvider).value ?? const <DeliveryPartnerModel>[];
    final products =
        ref.watch(productsProvider).value ?? const <ProductModel>[];
    final today = ref.watch(clockProvider)();

    final awaitingApproval =
        users
            .where(
              (user) =>
                  user.wholesaleApprovalStatus ==
                      WholesaleApprovalStatus.pending &&
                  user.hasBusinessDetails,
            )
            .length +
        partners
            .where(
              (partner) =>
                  partner.kycStatus == KycStatus.pending &&
                  partner.hasKycDetails,
            )
            .length;
    final lowStock = products
        .where((product) => !product.inStock || product.isLowStock)
        .length;

    return AdminPage(
      title: 'Dashboard',
      children: [
        AsyncPanel<List<OrderModel>>(
          value: orders,
          builder: (orders) {
            final todays = [
              for (final order in orders)
                if (isSameDay(order.createdAt, today)) order,
            ];
            final sales = todays
                .where(countsAsSale)
                .fold<double>(0, (sum, order) => sum + order.totals.grandTotal);
            final live = [
              for (final order in orders)
                if (order.isActive && order.status != OrderStatus.placed) order,
            ];
            final byId = {for (final user in users) user.uid: user};

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    // Two to a row on a phone; a fixed size where there is
                    // room for more.
                    final width = constraints.maxWidth < 520
                        ? (constraints.maxWidth - AppSpacing.md) / 2
                        : 220.0;
                    Widget kpi(String label, String value) =>
                        _Kpi(label: label, value: value, width: width);
                    return Wrap(
                      spacing: AppSpacing.md,
                      runSpacing: AppSpacing.md,
                      children: [
                        kpi('Orders today', '${todays.length}'),
                        kpi('Sales today', formatPrice(sales)),
                        kpi('Orders in progress', '${live.length}'),
                        kpi('Waiting for approval', '$awaitingApproval'),
                        kpi('Low or out of stock', '$lowStock'),
                      ],
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.xl),
                Panel(
                  title: 'Live Orders',
                  child: AdminTable(
                    columns: const [
                      'Order',
                      'Customer',
                      'Type',
                      'Amount',
                      'Status',
                    ],
                    empty: 'No orders in progress.',
                    rows: [
                      for (final order in live.take(15))
                        DataRow(
                          onSelectChanged: (_) =>
                              showOrderDialog(context, order.id),
                          cells: [
                            DataCell(Text(orderReference(order.id))),
                            DataCell(Text(buyerLabel(byId[order.userId]))),
                            DataCell(Text(orderTypeLabel(order))),
                            DataCell(
                              Text(formatPrice(order.totals.grandTotal)),
                            ),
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
              ],
            );
          },
        ),
      ],
    );
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi({required this.label, required this.value, required this.width});

  final String label;
  final String value;
  final double width;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SizedBox(
      width: width,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(value, style: textTheme.headlineSmall),
            ],
          ),
        ),
      ),
    );
  }
}
