import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import 'buyer_config.dart';
import 'location/delivery_map.dart';
import 'location/location_service.dart';
import 'orders/order_providers.dart';
import 'orders/tracking_map.dart';
import 'router.dart';
import 'session/session_controller.dart';

// Every backend and device dependency is a provider, so tests can replace
// any of them with a fake.

final authServiceProvider = Provider<AuthService>((ref) => AuthService());

final userRepositoryProvider = Provider<UserRepository>(
  (ref) => UserRepository(),
);

final serviceabilityServiceProvider = Provider<ServiceabilityService>(
  (ref) => ServiceabilityService(),
);

final launchInterestRepositoryProvider = Provider<LaunchInterestRepository>(
  (ref) => LaunchInterestRepository(),
);

final categoryRepositoryProvider = Provider<CategoryRepository>(
  (ref) => CategoryRepository(),
);

final productRepositoryProvider = Provider<ProductRepository>(
  (ref) => ProductRepository(),
);

final bannerRepositoryProvider = Provider<BannerRepository>(
  (ref) => BannerRepository(),
);

final cartRepositoryProvider = Provider<CartRepository>(
  (ref) => CartRepository(),
);

final priceResolverServiceProvider = Provider<PriceResolverService>(
  (ref) => PriceResolverService(),
);

final orderRepositoryProvider = Provider<OrderRepository>(
  (ref) => OrderRepository(),
);

final deliveryRepositoryProvider = Provider<DeliveryRepository>(
  (ref) => DeliveryRepository(),
);

final trackingMapBuilderProvider = Provider<TrackingMapBuilder>(
  (ref) => buildGoogleTrackingMap,
);

final storageServiceProvider = Provider<StorageService>(
  (ref) => StorageService(),
);

final documentPickerProvider = Provider<DocumentPicker>(
  (ref) => pickDocumentFromDevice,
);

final couponRepositoryProvider = Provider<CouponRepository>(
  (ref) => CouponRepository(),
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(),
);

final zoneRepositoryProvider = Provider<ZoneRepository>(
  (ref) => ZoneRepository(),
);

/// The current time. A provider so tests can fix the clock.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final locationServiceProvider = Provider<LocationService>(
  (ref) => DeviceLocationService(),
);

final deliveryMapBuilderProvider = Provider<DeliveryMapBuilder>(
  (ref) => buildGoogleDeliveryMap,
);

/// Registers the phone for the shopper's order updates.
final pushRegistrarProvider = Provider<PushRegistrar>(
  (ref) => FcmPushRegistrar(),
);

final sessionProvider = Provider<SessionController>((ref) {
  final session = SessionController(
    auth: ref.watch(authServiceProvider),
    users: ref.watch(userRepositoryProvider),
    serviceability: ref.watch(serviceabilityServiceProvider),
    accountType: ref.watch(buyerConfigProvider).accountType,
    push: ref.watch(pushRegistrarProvider),
  )..start();
  ref.onDispose(session.dispose);
  return session;
});

final routerProvider = Provider<GoRouter>((ref) {
  final router = buildRouter(ref.watch(sessionProvider));
  ref.onDispose(router.dispose);
  return router;
});
