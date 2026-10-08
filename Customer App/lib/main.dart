import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:theMart_buyer/the_mart_buyer.dart';

import 'firebase_options_dev.dart';

/// The Customer App is the shared buyer app run with the customer config.
/// Everything else is in `shared/theMart_buyer`.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await startMonitoring();
  runApp(
    ProviderScope(
      overrides: [
        buyerConfigProvider.overrideWithValue(BuyerAppConfig.customer),
      ],
      child: const BuyerApp(),
    ),
  );
}
