import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:theMart_shared/the_mart_shared.dart';

import 'providers.dart';

/// The Mart Partner: the app delivery partners use. It delivers orders from
/// both the Customer App and the Wholesaler App, and does not need to know
/// which one an order came from.
class PartnerApp extends ConsumerWidget {
  const PartnerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Reports the partner's position for as long as they are on duty.
    ref.watch(locationReporterProvider);

    return MaterialApp.router(
      title: 'The Mart Partner',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      scaffoldMessengerKey: ref.watch(messengerKeyProvider),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
