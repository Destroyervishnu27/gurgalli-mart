import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../deliveries/delivery_summary.dart';
import '../../providers.dart';

/// How long an offer stays open, counted from when it was made.
const offerSeconds = 60;

/// The least time a partner gets to answer once the offer is on screen,
/// however late they opened the app.
const minimumAnswerSeconds = 15;

/// Incoming Order Alert (Requirements doc, Delivery Boy wireframe 3): what
/// the job pays, where it goes, and Accept or Reject against a countdown.
/// An offer left unanswered is rejected, so it can go to someone else.
class IncomingOrderScreen extends ConsumerWidget {
  const IncomingOrderScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);

    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final offer = session.openDelivery;
        // The router leaves this screen as soon as the offer is answered.
        if (offer == null || offer.status != DeliveryStatus.assigned) {
          return const Scaffold(body: SizedBox.shrink());
        }
        // Keyed by the offer, so a new one starts a fresh countdown.
        return _Offer(key: ValueKey(offer.id), offer: offer);
      },
    );
  }
}

class _Offer extends ConsumerStatefulWidget {
  const _Offer({super.key, required this.offer});

  final DeliveryModel offer;

  @override
  ConsumerState<_Offer> createState() => _OfferState();
}

class _OfferState extends ConsumerState<_Offer> {
  late int _secondsLeft;
  Timer? _timer;
  bool _answering = false;

  @override
  void initState() {
    super.initState();
    final made = widget.offer.createdAt;
    final elapsed = made == null
        ? 0
        : ref.read(clockProvider)().difference(made).inSeconds;
    _secondsLeft = (offerSeconds - elapsed).clamp(
      minimumAnswerSeconds,
      offerSeconds,
    );
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _tick() {
    if (!mounted || _answering) return;
    setState(() => _secondsLeft--);
    if (_secondsLeft <= 0) _answer(accept: false);
  }

  Future<void> _answer({required bool accept}) async {
    if (_answering) return;
    setState(() => _answering = true);
    final service = ref.read(deliveryServiceProvider);
    try {
      if (accept) {
        await service.accept(widget.offer.id);
      } else {
        await service.reject(widget.offer.id);
      }
      // The delivery changes and the router moves on.
    } catch (error) {
      if (!mounted) return;
      showMessage(ref, deliveryErrorMessage(error));
      setState(() {
        _answering = false;
        // Time to try again rather than rejecting on the next tick.
        if (_secondsLeft < minimumAnswerSeconds) {
          _secondsLeft = minimumAnswerSeconds;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final offer = widget.offer;
    final textTheme = Theme.of(context).textTheme;
    final seconds = _secondsLeft < 0 ? 0 : _secondsLeft;
    final countdown =
        '${(seconds ~/ 60).toString().padLeft(2, '0')}:'
        '${(seconds % 60).toString().padLeft(2, '0')}';

    return PopScope(
      canPop: false,
      child: DarkStatusBar(
        child: Scaffold(
          backgroundColor: AppColors.surface,
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.notifications_active_outlined,
                      size: 56,
                      color: context.brand.primary,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'New delivery request',
                      style: textTheme.titleMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${formatPrice(offer.earning)} Earnings',
                      style: textTheme.headlineLarge,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          children: [
                            _Stop(
                              icon: Icons.storefront_outlined,
                              label: 'Pick up',
                              title: offer.storeName,
                              detail: offer.storeAddress,
                            ),
                            const Divider(height: AppSpacing.xl),
                            _Stop(
                              icon: Icons.location_on_outlined,
                              label: 'Deliver to',
                              title: offer.customerName,
                              detail: offer.dropAddress,
                            ),
                            const Divider(height: AppSpacing.xl),
                            // Wraps onto two lines on a narrow screen.
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              spacing: AppSpacing.lg,
                              runSpacing: AppSpacing.xs,
                              children: [
                                Text(
                                  '${formatDistance(offer.distanceKm)} • '
                                  '${offer.itemCount} '
                                  '${offer.itemCount == 1 ? 'item' : 'items'}',
                                  style: textTheme.bodyMedium,
                                ),
                                Text(
                                  'Collect ${formatPrice(offer.cashToCollect)}',
                                  style: textTheme.titleSmall,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Row(
                      children: [
                        Expanded(
                          child: AppButton(
                            label: 'Reject',
                            variant: AppButtonVariant.secondary,
                            expand: true,
                            onPressed: _answering
                                ? null
                                : () => _answer(accept: false),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: AppButton(
                            label: 'Accept ($countdown)',
                            expand: true,
                            isLoading: _answering,
                            onPressed: () => _answer(accept: true),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One end of the trip: the store, or the buyer.
class _Stop extends StatelessWidget {
  const _Stop({
    required this.icon,
    required this.label,
    required this.title,
    required this.detail,
  });

  final IconData icon;
  final String label;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: context.brand.primary),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: textTheme.bodySmall),
              if (title.isNotEmpty) Text(title, style: textTheme.titleSmall),
              if (detail.isNotEmpty) Text(detail, style: textTheme.bodyMedium),
            ],
          ),
        ),
      ],
    );
  }
}
