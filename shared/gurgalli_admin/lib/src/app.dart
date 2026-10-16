import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import 'providers.dart';

/// The whole admin panel. It lays itself out for a browser window or a
/// phone, so the Admin Web and Admin Mobile apps run the same screens.
class AdminApp extends ConsumerWidget {
  const AdminApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Gurgalli Admin',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.forBrand(AppColors.adminNavy),
      scaffoldMessengerKey: ref.watch(messengerKeyProvider),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
