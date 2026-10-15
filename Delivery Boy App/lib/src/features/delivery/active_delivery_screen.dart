import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../deliveries/delivery_summary.dart';
import '../../providers.dart';
import '../../router.dart';
import 'delivery_code_sheet.dart';

/// Navigation & Delivery (Requirements doc, Delivery Boy wireframe 4). The
/// delivery has two legs: to the store, where the partner checks off what
/// they collect, then to the buyer, where the buyer's code completes it.
class ActiveDeliveryScreen extends ConsumerWidget {
  const ActiveDeliveryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);

    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final delivery = session.openDelivery;
        // The router leaves this screen as soon as the delivery is done.
        if (delivery == null || delivery.status == DeliveryStatus.assigned) {
          return const Scaffold(body: SizedBox.shrink());
        }
        return _Delivery(key: ValueKey(delivery.id), delivery: delivery);
      },
    );
  }
}

class _Delivery extends ConsumerStatefulWidget {
  const _Delivery({super.key, required this.delivery});

  final DeliveryModel delivery;

  @override
  ConsumerState<_Delivery> createState() => _DeliveryState();
}

class _DeliveryState extends ConsumerState<_Delivery> {
  /// The lines of the order the partner has ticked off at the store.
  final Set<String> _collected = {};
  bool _busy = false;

  bool get _toStore => widget.delivery.status == DeliveryStatus.accepted;

  Future<void> _open(Uri uri, String fallback) async {
    final opened = await ref.read(launcherProvider)(uri);
    if (!opened) showMessage(ref, fallback);
  }

  /// Hands the trip to a maps app for turn-by-turn directions.
  Future<void> _navigate() async {
    final target = _toStore
        ? widget.delivery.storeLocation
        : widget.delivery.dropLocation;
    if (target == null) return;
    await _open(
      Uri.https('www.google.com', '/maps/dir/', {
        'api': '1',
        'destination': '${target.latitude},${target.longitude}',
        'travelmode': 'driving',
      }),
      'No maps app could be opened.',
    );
  }

  Future<void> _markPickedUp() async {
    setState(() => _busy = true);
    try {
      await ref.read(deliveryServiceProvider).markPickedUp(widget.delivery.id);
    } catch (error) {
      showMessage(ref, deliveryErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _enterCode() async {
    final delivery = widget.delivery;
    final delivered = await showDeliveryCodeSheet(context, delivery: delivery);
    if (delivered) {
      showMessage(
        ref,
        'Delivered. ${formatPrice(delivery.earning)} added to your earnings.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final delivery = widget.delivery;
    final textTheme = Theme.of(context).textTheme;
    final reporter = ref.watch(locationReporterProvider);
    final order = _toStore
        ? ref.watch(orderProvider(delivery.orderId)).value
        : null;
    final items = order?.items ?? const <OrderItem>[];
    final allCollected = items.every(
      (item) => _collected.contains(item.productId),
    );
    final target = _toStore ? delivery.storeLocation : delivery.dropLocation;

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () => context.go(Routes.home)),
        title: Text('Order ${orderReference(delivery.orderId)}'),
      ),
      body: ValueListenableBuilder<GeoPoint?>(
        valueListenable: reporter.position,
        builder: (context, me, _) {
          final away = me == null || target == null
              ? null
              : distanceKm(
                  me.latitude,
                  me.longitude,
                  target.latitude,
                  target.longitude,
                );

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                child: SizedBox(
                  height: 260,
                  child: ref.watch(partnerMapBuilderProvider)(
                    me: me,
                    store: delivery.storeLocation,
                    drop: delivery.dropLocation,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Card(
                child: ListTile(
                  leading: Icon(
                    _toStore
                        ? Icons.storefront_outlined
                        : Icons.location_on_outlined,
                  ),
                  title: Text(
                    _toStore ? 'Go to the store' : 'Go to the customer',
                  ),
                  trailing: away == null
                      ? null
                      : Chip(
                          label: Text('${formatDistance(away)} away'),
                          visualDensity: VisualDensity.compact,
                        ),
                ),
              ),
              Card(
                child: ListTile(
                  leading: CircleAvatar(
                    child: Icon(_toStore ? Icons.store : Icons.person),
                  ),
                  title: Text(
                    _toStore
                        ? delivery.storeName
                        : (delivery.customerName.isEmpty
                              ? 'Customer'
                              : delivery.customerName),
                  ),
                  subtitle: Text(
                    _toStore ? delivery.storeAddress : delivery.dropAddress,
                  ),
                  trailing: _toStore || delivery.customerPhone.isEmpty
                      ? null
                      : OutlinedButton(
                          onPressed: () => _open(
                            Uri(scheme: 'tel', path: delivery.customerPhone),
                            'Call ${delivery.customerPhone}',
                          ),
                          child: const Text('CALL'),
                        ),
                ),
              ),
              if (_toStore && items.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Text('Pickup checklist', style: textTheme.titleMedium),
                const Divider(),
                for (final item in items)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text('${item.qty} × ${item.name}'),
                    value: _collected.contains(item.productId),
                    onChanged: (ticked) => setState(
                      () => ticked == true
                          ? _collected.add(item.productId)
                          : _collected.remove(item.productId),
                    ),
                  ),
              ],
              if (!_toStore) ...[
                const SizedBox(height: AppSpacing.sm),
                Card(
                  color: AppColors.primaryLight,
                  child: ListTile(
                    leading: const Icon(Icons.payments_outlined),
                    title: const Text('Collect in cash'),
                    trailing: Text(
                      formatPrice(delivery.cashToCollect),
                      style: textTheme.titleLarge,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: 'Navigate',
                icon: Icons.navigation_outlined,
                variant: AppButtonVariant.secondary,
                expand: true,
                onPressed: target == null ? null : _navigate,
              ),
              const SizedBox(height: AppSpacing.md),
              if (_toStore)
                AppButton(
                  label: 'Picked Up',
                  expand: true,
                  isLoading: _busy,
                  onPressed: allCollected ? _markPickedUp : null,
                )
              else
                AppButton(
                  label: 'Enter Delivery Code',
                  expand: true,
                  onPressed: _enterCode,
                ),
            ],
          );
        },
      ),
    );
  }
}
