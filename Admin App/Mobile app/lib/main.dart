import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_admin/gurgalli_admin.dart';

import 'firebase_options_dev.dart';

/// The Admin Mobile app is the shared admin panel run on a phone. It is the
/// same panel as Admin Web, laid out for a small screen. Everything else is
/// in `shared/gurgalli_admin`.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await startMonitoring();
  runApp(const ProviderScope(child: AdminApp()));
}
