import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import 'providers.dart';

/// Gurgalli Partner: the app delivery partners use. It delivers orders from
/// both the Customer App and the Wholesaler App, and does not need to know
/// which one an order came from.
class PartnerApp extends ConsumerWidget {
  const PartnerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Reports the partner's position for as long as they are on duty.
    ref.watch(locationReporterProvider);

    return MaterialApp.router(
      title: 'Gurgalli Partner',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.forBrand(AppColors.partnerGreen),
      scaffoldMessengerKey: ref.watch(messengerKeyProvider),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
