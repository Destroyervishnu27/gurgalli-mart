import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../providers.dart';
import '../../widgets/admin_page.dart';
import '../orders/order_labels.dart';

/// What one kind of buyer brought in over a period.
class SalesSummary {
  const SalesSummary({this.orders = 0, this.revenue = 0});

  final int orders;
  final double revenue;

  double get averageOrder => orders == 0 ? 0 : revenue / orders;
}

/// Sales over a period, split the way the business is: retail against
/// wholesale.
class SalesReport {
  SalesReport(List<OrderModel> orders, {required DateTime since}) {
    var retailOrders = 0, wholesaleOrders = 0;
    var retailRevenue = 0.0, wholesaleRevenue = 0.0;
    final units = <String, int>{};
    for (final order in orders) {
      final placed = order.createdAt;
      if (placed == null || placed.isBefore(since)) continue;
      if (order.status == OrderStatus.cancelled ||
          order.status == OrderStatus.refunded) {
        cancelled++;
        continue;
      }
      if (!countsAsSale(order)) continue;
      if (order.accountTypeAtOrder == AccountType.wholesaler) {
        wholesaleOrders++;
        wholesaleRevenue += order.totals.grandTotal;
      } else {
        retailOrders++;
        retailRevenue += order.totals.grandTotal;
      }
      for (final item in order.items) {
        units[item.name] = (units[item.name] ?? 0) + item.qty;
      }
    }
    retail = SalesSummary(orders: retailOrders, revenue: retailRevenue);
    wholesale = SalesSummary(
      orders: wholesaleOrders,
      revenue: wholesaleRevenue,
    );
    topProducts =
        (units.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
            .take(8)
            .toList();
  }

  late final SalesSummary retail;
  late final SalesSummary wholesale;

  /// Orders in the period that were cancelled or refunded.
  int cancelled = 0;

  /// The best sellers by units, most first.
  late final List<MapEntry<String, int>> topProducts;

  double get revenue => retail.revenue + wholesale.revenue;
  int get orders => retail.orders + wholesale.orders;
}

/// Analytics & Reports (Requirements doc, Admin wireframe 10): sales split
/// by retail and wholesale, and what sells most.
class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen> {
  int _days = 7;

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final since = DateTime(now.year, now.month, now.day - (_days - 1));
    final textTheme = Theme.of(context).textTheme;

    return AdminPage(
      title: 'Analytics',
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            for (final (days, label) in const [
              (1, 'Today'),
              (7, 'Last 7 days'),
              (30, 'Last 30 days'),
            ])
              ChoiceChip(
                label: Text(label),
                selected: _days == days,
                onSelected: (_) => setState(() => _days = days),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        AsyncPanel<List<OrderModel>>(
          value: ref.watch(ordersProvider),
          builder: (orders) {
            final report = SalesReport(orders, since: since);
            final mostUnits = report.topProducts.isEmpty
                ? 1
                : report.topProducts.first.value;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Panel(
                  title: 'Sales',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${formatPrice(report.revenue)} from '
                        '${report.orders} '
                        '${report.orders == 1 ? 'order' : 'orders'}',
                        style: textTheme.headlineSmall,
                      ),
                      if (report.cancelled > 0)
                        Text(
                          '${report.cancelled} cancelled or refunded, not counted',
                          style: textTheme.bodySmall,
                        ),
                      const SizedBox(height: AppSpacing.lg),
                      _Split(
                        label: 'Retail',
                        summary: report.retail,
                        share: report.revenue == 0
                            ? 0
                            : report.retail.revenue / report.revenue,
                        color: context.brand.primary,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _Split(
                        label: 'Wholesale',
                        summary: report.wholesale,
                        share: report.revenue == 0
                            ? 0
                            : report.wholesale.revenue / report.revenue,
                        color: AppColors.accent,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Panel(
                  title: 'Best Sellers',
                  child: report.topProducts.isEmpty
                      ? const Text('Nothing sold in this period.')
                      : Column(
                          children: [
                            for (final entry in report.topProducts)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: AppSpacing.xs,
                                ),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 200,
                                      child: Text(
                                        entry.key,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Expanded(
                                      child: LinearProgressIndicator(
                                        value: entry.value / mostUnits,
                                        minHeight: 10,
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 80,
                                      child: Text(
                                        '${entry.value} sold',
                                        textAlign: TextAlign.end,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Worked out from the most recent 200 orders.',
                  style: textTheme.bodySmall,
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _Split extends StatelessWidget {
  const _Split({
    required this.label,
    required this.summary,
    required this.share,
    required this.color,
  });

  final String label;
  final SalesSummary summary;

  /// This kind of buyer's part of all revenue, 0 to 1.
  final double share;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: textTheme.titleSmall)),
            Text(
              '${formatPrice(summary.revenue)} • ${(share * 100).round()}%',
              style: textTheme.titleSmall,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        LinearProgressIndicator(
          value: share,
          minHeight: 10,
          color: color,
          borderRadius: BorderRadius.circular(5),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '${summary.orders} ${summary.orders == 1 ? 'order' : 'orders'}'
          '${summary.orders == 0 ? '' : ' • average ${formatPrice(summary.averageOrder)}'}',
          style: textTheme.bodySmall,
        ),
      ],
    );
  }
}
