import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../deliveries/delivery_summary.dart';
import '../../location/partner_location.dart';
import '../../providers.dart';
import '../../router.dart';

/// Duty Home (Requirements doc, Delivery Boy wireframe 2): who is signed
/// in, what today has earned, where the partner is, and the duty toggle.
/// Orders are only offered while the partner is on duty.
class DutyHomeScreen extends ConsumerStatefulWidget {
  const DutyHomeScreen({super.key});

  @override
  ConsumerState<DutyHomeScreen> createState() => _DutyHomeScreenState();
}

class _DutyHomeScreenState extends ConsumerState<DutyHomeScreen> {
  bool _changingDuty = false;

  Future<void> _setDuty(bool online) async {
    setState(() => _changingDuty = true);
    try {
      final service = ref.read(deliveryServiceProvider);
      if (online) {
        final here = await ref.read(locationServiceProvider).current();
        ref.read(locationReporterProvider).seed(here);
        await service.goOnline(lat: here.latitude, lng: here.longitude);
      } else {
        await service.goOffline();
      }
    } on LocationException catch (error) {
      showMessage(ref, error.message);
    } catch (error) {
      showMessage(ref, deliveryErrorMessage(error));
    } finally {
      if (mounted) setState(() => _changingDuty = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final reporter = ref.watch(locationReporterProvider);
    final now = ref.watch(clockProvider)();
    final textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final partner = session.partner;
        if (partner == null) return const SizedBox.shrink();
        final online = partner.isOnline;
        final today = deliveredToday(session.deliveries, now);
        final underWay = session.openDelivery;

        return Scaffold(
          appBar: AppBar(
            titleSpacing: AppSpacing.lg,
            title: Row(
              children: [
                const CircleAvatar(child: Icon(Icons.person)),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        partner.name,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium?.copyWith(
                          color: AppColors.textOnPrimary,
                        ),
                      ),
                      Text(
                        partner.phone,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.textOnPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                Chip(
                  label: Text(online ? 'ONLINE' : 'OFFLINE'),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Card(
                child: ListTile(
                  title: const Text("Today's earnings"),
                  subtitle: Text(
                    today.length == 1
                        ? '1 delivery'
                        : '${today.length} deliveries',
                  ),
                  trailing: Text(
                    formatPrice(totalEarning(today)),
                    style: textTheme.headlineSmall,
                  ),
                ),
              ),
              if (underWay != null) ...[
                const SizedBox(height: AppSpacing.md),
                Card(
                  color: AppColors.primaryLight,
                  child: ListTile(
                    leading: const Icon(Icons.delivery_dining),
                    title: Text(
                      'Delivery ${orderReference(underWay.orderId)} in progress',
                    ),
                    subtitle: Text(underWay.dropAddress),
                    trailing: const Icon(Icons.chevron_right),
                    // Not pushed: the router has to be able to close the screen
                    // itself when the delivery ends.
                    onTap: () => context.go(Routes.delivery),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                child: SizedBox(
                  height: 280,
                  child: ValueListenableBuilder<GeoPoint?>(
                    valueListenable: reporter.position,
                    builder: (context, position, _) => ref.watch(
                      partnerMapBuilderProvider,
                    )(me: position ?? partner.currentLocation),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Duty Status', style: textTheme.titleMedium),
              const Divider(),
              Card(
                child: SwitchListTile(
                  title: Text(online ? 'You are on duty' : 'You are off duty'),
                  subtitle: Text(
                    online
                        ? 'New orders will be offered to you'
                        : 'Go on duty to receive orders',
                  ),
                  value: online,
                  onChanged: _changingDuty ? null : _setDuty,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
