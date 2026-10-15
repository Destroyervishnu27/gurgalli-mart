import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../buyer_config.dart';
import '../../providers.dart';
import '../../session/session_controller.dart';

/// Shown while the session loads (Requirements doc, wireframe 1). If loading
/// fails it offers a retry instead of leaving the shopper stuck.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final config = ref.watch(buyerConfigProvider);

    return ListenableBuilder(
      listenable: session,
      builder: (context, _) => BrandSplash(
        color: config.brandColor,
        tagline: config.tagline,
        failed: session.status == SessionStatus.failed,
        onRetry: session.retry,
      ),
    );
  }
}
