import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../providers.dart';
import '../../session/session_controller.dart';

/// The Delivery Partner app's colour, the same one its icon and the phone's
/// splash screen use (`flutter_native_splash` in pubspec.yaml).
const partnerBrandColor = AppColors.partnerGreen;

/// Shown while the session loads. If loading fails it offers a retry
/// instead of leaving the partner stuck.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);

    return ListenableBuilder(
      listenable: session,
      builder: (context, _) => BrandSplash(
        color: partnerBrandColor,
        tagline: 'Deliver with Gurgalli Mart',
        failed: session.status == SessionStatus.failed,
        onRetry: session.retry,
      ),
    );
  }
}
