import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_performance/firebase_performance.dart';
import 'package:flutter/foundation.dart';

/// Turns on crash reporting and performance monitoring for a mobile app.
/// Call it in `main`, straight after `Firebase.initializeApp`.
///
/// Every error Flutter or the platform would otherwise drop is sent to
/// Firebase Crashlytics, and Firebase Performance Monitoring records app
/// start time and network requests. Nothing is collected from a debug
/// build, so development does not fill the dashboards with noise.
///
/// Does nothing on the web: Crashlytics has no web support.
Future<void> startMonitoring() async {
  if (kIsWeb) return;
  final collect = !kDebugMode;
  try {
    final crashlytics = FirebaseCrashlytics.instance;
    await crashlytics.setCrashlyticsCollectionEnabled(collect);
    await FirebasePerformance.instance.setPerformanceCollectionEnabled(collect);

    final report = FlutterError.onError;
    FlutterError.onError = (details) {
      crashlytics.recordFlutterFatalError(details);
      report?.call(details);
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      crashlytics.recordError(error, stack, fatal: true);
      return true;
    };
  } catch (error) {
    // Monitoring must never be the reason an app fails to start.
    debugPrint('Monitoring could not start: $error');
  }
}
