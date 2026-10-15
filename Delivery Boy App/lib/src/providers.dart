import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';
import 'package:url_launcher/url_launcher.dart';

import 'location/location_reporter.dart';
import 'location/partner_location.dart';
import 'location/partner_map.dart';
import 'router.dart';
import 'session/session_controller.dart';

// Every backend and device dependency is a provider, so tests can replace
// any of them with a fake.

final authServiceProvider = Provider<AuthService>((ref) => AuthService());

final partnerRepositoryProvider = Provider<DeliveryPartnerRepository>(
  (ref) => DeliveryPartnerRepository(),
);

final deliveryRepositoryProvider = Provider<DeliveryRepository>(
  (ref) => DeliveryRepository(),
);

final deliveryServiceProvider = Provider<DeliveryService>(
  (ref) => DeliveryService(),
);

final orderRepositoryProvider = Provider<OrderRepository>(
  (ref) => OrderRepository(),
);

final withdrawalRepositoryProvider = Provider<WithdrawalRepository>(
  (ref) => WithdrawalRepository(),
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(),
);

final storageServiceProvider = Provider<StorageService>(
  (ref) => StorageService(),
);

final documentPickerProvider = Provider<DocumentPicker>(
  (ref) => pickDocumentFromDevice,
);

final pushRegistrarProvider = Provider<PushRegistrar>(
  (ref) => FcmPushRegistrar(collection: FirestoreCollections.deliveryPartners),
);

final locationServiceProvider = Provider<PartnerLocationService>(
  (ref) => DevicePartnerLocationService(),
);

final partnerMapBuilderProvider = Provider<PartnerMapBuilder>(
  (ref) => buildGooglePartnerMap,
);

/// The current time. A provider so tests can fix the clock.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Opens a link in another app: the dialler for `tel:`, a maps app for
/// directions. Returns false if the device cannot. A provider so tests can
/// record what was opened instead.
final launcherProvider = Provider<Future<bool> Function(Uri uri)>(
  (ref) => (uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  },
);

/// For messages that outlive the screen that caused them, such as
/// "Delivered" shown after the delivery screen has closed.
final messengerKeyProvider = Provider<GlobalKey<ScaffoldMessengerState>>(
  (ref) => GlobalKey<ScaffoldMessengerState>(),
);

final sessionProvider = Provider<SessionController>((ref) {
  final session = SessionController(
    auth: ref.watch(authServiceProvider),
    partners: ref.watch(partnerRepositoryProvider),
    deliveries: ref.watch(deliveryRepositoryProvider),
    service: ref.watch(deliveryServiceProvider),
    push: ref.watch(pushRegistrarProvider),
  )..start();
  ref.onDispose(session.dispose);
  return session;
});

final locationReporterProvider = Provider<LocationReporter>((ref) {
  final reporter = LocationReporter(
    session: ref.watch(sessionProvider),
    location: ref.watch(locationServiceProvider),
    partners: ref.watch(partnerRepositoryProvider),
    deliveries: ref.watch(deliveryRepositoryProvider),
  );
  ref.onDispose(reporter.dispose);
  return reporter;
});

final routerProvider = Provider<GoRouter>((ref) {
  final router = buildRouter(ref.watch(sessionProvider));
  ref.onDispose(router.dispose);
  return router;
});

/// The order behind a delivery, for the pickup checklist. The backend lets
/// a partner read only the order assigned to them.
final orderProvider = StreamProvider.family<OrderModel?, String>(
  (ref, orderId) => ref.watch(orderRepositoryProvider).watch(orderId),
);

/// A partner's payout requests, newest first.
final withdrawalsProvider =
    StreamProvider.family<List<WithdrawalModel>, String>(
      (ref, partnerId) =>
          ref.watch(withdrawalRepositoryProvider).watchForPartner(partnerId),
    );

/// The number partners can call for help, once the admin has set one.
final supportPhoneProvider = StreamProvider<String?>(
  (ref) => ref.watch(settingsRepositoryProvider).watchSupportPhone(),
);

/// Shows [message] at the bottom of whatever screen is open.
void showMessage(WidgetRef ref, String message) {
  ref.read(messengerKeyProvider).currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
