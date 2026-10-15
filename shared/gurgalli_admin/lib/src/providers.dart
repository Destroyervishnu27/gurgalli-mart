import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';
import 'package:url_launcher/url_launcher.dart';

import 'router.dart';
import 'session/admin_session.dart';
import 'widgets/zone_map.dart';

// Every backend and device dependency is a provider, so tests can replace
// any of them with a fake.

final authServiceProvider = Provider<AuthService>((ref) => AuthService());

final adminServiceProvider = Provider<AdminService>((ref) => AdminService());

final productRepositoryProvider = Provider<ProductRepository>(
  (ref) => ProductRepository(),
);

final categoryRepositoryProvider = Provider<CategoryRepository>(
  (ref) => CategoryRepository(),
);

final orderRepositoryProvider = Provider<OrderRepository>(
  (ref) => OrderRepository(),
);

final userRepositoryProvider = Provider<UserRepository>(
  (ref) => UserRepository(),
);

final partnerRepositoryProvider = Provider<DeliveryPartnerRepository>(
  (ref) => DeliveryPartnerRepository(),
);

final withdrawalRepositoryProvider = Provider<WithdrawalRepository>(
  (ref) => WithdrawalRepository(),
);

final zoneRepositoryProvider = Provider<ZoneRepository>(
  (ref) => ZoneRepository(),
);

final couponRepositoryProvider = Provider<CouponRepository>(
  (ref) => CouponRepository(),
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

final zoneMapBuilderProvider = Provider<ZoneMapBuilder>(
  (ref) => buildOpenStreetZoneMap,
);

/// The current time. A provider so tests can fix the clock.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Opens a link outside the panel, such as an uploaded document in a new
/// browser tab. Returns false if it cannot. A provider so tests can record
/// what was opened instead.
final launcherProvider = Provider<Future<bool> Function(Uri uri)>(
  (ref) => (uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  },
);

final messengerKeyProvider = Provider<GlobalKey<ScaffoldMessengerState>>(
  (ref) => GlobalKey<ScaffoldMessengerState>(),
);

final sessionProvider = Provider<AdminSession>((ref) {
  final session = AdminSession(ref.watch(authServiceProvider))..start();
  ref.onDispose(session.dispose);
  return session;
});

final routerProvider = Provider<GoRouter>((ref) {
  final router = buildRouter(ref.watch(sessionProvider));
  ref.onDispose(router.dispose);
  return router;
});

// ---- Live data. Every list here is one the security rules give admins. ----

final productsProvider = StreamProvider<List<ProductModel>>(
  (ref) => ref.watch(productRepositoryProvider).watchAll(),
);

final categoriesProvider = StreamProvider<List<CategoryModel>>(
  (ref) => ref.watch(categoryRepositoryProvider).watchAll(),
);

final ordersProvider = StreamProvider<List<OrderModel>>(
  (ref) => ref.watch(orderRepositoryProvider).watchRecent(),
);

final usersProvider = StreamProvider<List<UserModel>>(
  (ref) => ref.watch(userRepositoryProvider).watchAll(),
);

final partnersProvider = StreamProvider<List<DeliveryPartnerModel>>(
  (ref) => ref.watch(partnerRepositoryProvider).watchAll(),
);

final withdrawalsProvider = StreamProvider<List<WithdrawalModel>>(
  (ref) => ref.watch(withdrawalRepositoryProvider).watchAll(),
);

final zonesProvider = StreamProvider<List<ZoneModel>>(
  (ref) => ref.watch(zoneRepositoryProvider).watchAll(),
);

final couponsProvider = StreamProvider<List<CouponModel>>(
  (ref) => ref.watch(couponRepositoryProvider).watchAll(),
);

final checkoutSettingsProvider = StreamProvider<CheckoutSettings>(
  (ref) => ref.watch(settingsRepositoryProvider).watchCheckout(),
);

final partnerPayProvider = StreamProvider<({double basePay, double perKmPay})>(
  (ref) => ref.watch(settingsRepositoryProvider).watchPartnerPay(),
);

final supportPhoneProvider = StreamProvider<String?>(
  (ref) => ref.watch(settingsRepositoryProvider).watchSupportPhone(),
);

/// The pricing the admin entered for a product. Read once per product and
/// refreshed after a save.
final pricingProvider = FutureProvider.family<ProductPricingModel?, String>(
  (ref, productId) =>
      ref.watch(productRepositoryProvider).getPricing(productId),
);

/// Shows [message] at the bottom of whatever screen is open.
void showMessage(WidgetRef ref, String message) {
  ref.read(messengerKeyProvider).currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
