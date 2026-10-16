import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import 'buyer_config.dart';
import 'providers.dart';

/// The whole shopping app. Which app it is, Customer or Wholesaler, comes
/// from [buyerConfigProvider]; there is no switch between them at run time.
class BuyerApp extends ConsumerWidget {
  const BuyerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: ref.watch(buyerConfigProvider).appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.forBrand(ref.watch(buyerConfigProvider).brandColor),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
