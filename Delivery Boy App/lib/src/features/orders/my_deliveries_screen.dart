import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../deliveries/delivery_summary.dart';
import '../../providers.dart';

/// Delivery History (Requirements doc, Delivery Boy wireframe 5): the
/// deliveries completed today or this week, and what each one paid.
class MyDeliveriesScreen extends ConsumerStatefulWidget {
  const MyDeliveriesScreen({super.key});

  @override
  ConsumerState<MyDeliveriesScreen> createState() => _MyDeliveriesScreenState();
}

class _MyDeliveriesScreenState extends ConsumerState<MyDeliveriesScreen> {
  bool _week = false;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final now = ref.watch(clockProvider)();
    final localizations = MaterialLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('My Deliveries')),
      body: ListenableBuilder(
        listenable: session,
        builder: (context, _) {
          final today = deliveredToday(session.deliveries, now);
          final week = deliveredThisWeek(session.deliveries, now);
          final shown = _week ? week : today;

          return ListView(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.xs,
                ),
                child: Wrap(
                  spacing: AppSpacing.sm,
                  children: [
                    ChoiceChip(
                      label: Text('Today (${today.length})'),
                      selected: !_week,
                      onSelected: (_) => setState(() => _week = false),
                    ),
                    ChoiceChip(
                      label: Text('This Week (${week.length})'),
                      selected: _week,
                      onSelected: (_) => setState(() => _week = true),
                    ),
                  ],
                ),
              ),
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.xxl),
                  child: Text(
                    _week
                        ? 'No deliveries in the last seven days.'
                        : 'No deliveries yet today.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                )
              else ...[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.sm,
                  ),
                  child: Text(
                    'Earned ${formatPrice(totalEarning(shown))}',
                    style: textTheme.titleSmall,
                  ),
                ),
                for (final delivery in shown) ...[
                  ListTile(
                    title: Text(
                      '${orderReference(delivery.orderId)} • '
                      '${delivery.dropAddress}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${localizations.formatShortMonthDay(delivery.deliveredAt!)}, '
                      '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(delivery.deliveredAt!))}'
                      ' • ${formatDistance(delivery.distanceKm)}',
                    ),
                    trailing: Chip(
                      label: Text(formatPrice(delivery.earning)),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  const Divider(height: 1),
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}
