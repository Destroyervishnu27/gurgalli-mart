import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_admin/gurgalli_admin.dart';

import 'firebase_options_dev.dart';

/// The Admin Web panel is the shared admin app run in a browser.
/// Everything else is in `shared/gurgalli_admin`.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const ProviderScope(child: AdminApp()));
}
