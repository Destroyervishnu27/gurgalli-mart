import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../location/location_service.dart';
import '../../providers.dart';

/// Out of Service Area (Requirements doc, wireframe 16): shown instead of
/// Home when the chosen location is outside every active delivery zone. The
/// shopper can pick another address or ask to be told when the area opens.
class OutOfServiceScreen extends ConsumerStatefulWidget {
  const OutOfServiceScreen({super.key, required this.point});

  /// The location the server said is not serviceable.
  final MapPoint point;

  @override
  ConsumerState<OutOfServiceScreen> createState() => _OutOfServiceScreenState();
}

class _OutOfServiceScreenState extends ConsumerState<OutOfServiceScreen> {
  bool _registering = false;
  bool _registered = false;

  Future<void> _notifyMe() async {
    final user = ref.read(sessionProvider).user;
    if (user == null) return;
    setState(() => _registering = true);
    try {
      await ref
          .read(launchInterestRepositoryProvider)
          .register(
            userId: user.uid,
            phone: user.phone,
            lat: widget.point.lat,
            lng: widget.point.lng,
          );
      if (!mounted) return;
      setState(() => _registered = true);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('We could not save that. Please try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _registering = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(title: const Text('Delivery Location')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            children: [
              const SizedBox(height: AppSpacing.xl),
              Container(
                width: 112,
                height: 112,
                decoration: const BoxDecoration(
                  color: AppColors.primaryLight,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.location_off_outlined,
                  size: 56,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(
                "Sorry, we don't deliver here yet",
                textAlign: TextAlign.center,
                style: textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Gurgalli Mart only delivers within a set distance of our stores, '
                'so your order always arrives fast.',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  'This address is outside all active delivery zones',
                  textAlign: TextAlign.center,
                  style: textTheme.labelLarge,
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              AppButton(
                label: 'Choose a Different Address',
                variant: AppButtonVariant.secondary,
                expand: true,
                onPressed: () => context.pop(),
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: _registered
                    ? "We'll let you know"
                    : 'Notify Me When We Launch Here',
                icon: _registered ? Icons.check : null,
                expand: true,
                isLoading: _registering,
                onPressed: _registered ? null : _notifyMe,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
