import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';
import 'package:gurgalli_buyer/src/app.dart';
import 'package:gurgalli_buyer/src/buyer_config.dart';
import 'package:gurgalli_buyer/src/location/location_service.dart';
import 'package:gurgalli_buyer/src/orders/order_providers.dart';
import 'package:gurgalli_buyer/src/providers.dart';

import 'catalogue_fakes.dart';
import 'checkout_fakes.dart';

export 'catalogue_fakes.dart';
export 'checkout_fakes.dart';

class FakeUser extends Fake implements User {
  FakeUser(this.uid, this.phoneNumber);

  @override
  final String uid;

  @override
  final String? phoneNumber;
}

class _FakeUserCredential extends Fake implements UserCredential {}

/// Phone sign-in without Firebase: any number gets a code "sent", and only
/// [correctCode] verifies.
class FakeAuthService extends Fake implements AuthService {
  FakeAuthService({User? signedInAs}) : _current = signedInAs;

  final _changes = StreamController<User?>.broadcast();
  User? _current;

  String correctCode = '123456';
  FirebaseAuthException? sendError;
  final List<String> codesSentTo = [];

  @override
  User? get currentUser => _current;

  @override
  Stream<User?> get authStateChanges async* {
    yield _current;
    yield* _changes.stream;
  }

  void _emit(User? user) {
    _current = user;
    _changes.add(user);
  }

  @override
  Future<void> sendOtp({
    required String phoneNumber,
    required void Function(String verificationId, int? resendToken) onCodeSent,
    required void Function(FirebaseAuthException error) onFailed,
    void Function(UserCredential credential)? onAutoVerified,
    int? resendToken,
    Duration timeout = const Duration(seconds: 60),
  }) async {
    final error = sendError;
    if (error != null) {
      onFailed(error);
      return;
    }
    codesSentTo.add(phoneNumber);
    onCodeSent('verification-${codesSentTo.length}', 1);
  }

  @override
  Future<UserCredential> verifyOtp({
    required String verificationId,
    required String smsCode,
  }) async {
    if (smsCode != correctCode) {
      throw FirebaseAuthException(code: 'invalid-verification-code');
    }
    _emit(FakeUser('uid-${codesSentTo.last}', codesSentTo.last));
    return _FakeUserCredential();
  }

  @override
  Future<void> signOut() async => _emit(null);
}

class FakeUserRepository extends Fake implements UserRepository {
  final Map<String, UserModel> users = {};
  final _changes = StreamController<String>.broadcast();

  /// When set, the next [get] throws it once.
  Object? getError;

  /// Changes a profile from the server's side, as an admin approving or
  /// rejecting a wholesaler does.
  void put(UserModel user) {
    users[user.uid] = user;
    _changes.add(user.uid);
  }

  @override
  Future<UserModel?> get(String id) async {
    final error = getError;
    if (error != null) {
      getError = null;
      throw error;
    }
    return users[id];
  }

  // A controller whose cancel completes at once; see FakeOrderRepository.
  @override
  Stream<UserModel?> watch(String id) {
    late final StreamController<UserModel?> controller;
    StreamSubscription<String>? changes;
    controller = StreamController<UserModel?>(
      onListen: () {
        controller.add(users[id]);
        changes = _changes.stream
            .where((changed) => changed == id)
            .listen((_) => controller.add(users[id]));
      },
      onCancel: () {
        changes?.cancel();
      },
    );
    return controller.stream;
  }

  @override
  Future<void> set(String id, UserModel value) async => users[id] = value;

  @override
  Future<void> updateName(String uid, String name) async =>
      users[uid] = users[uid]!.copyWith(name: name);

  @override
  Future<void> updateAddresses(
    String uid,
    List<AddressModel> addresses,
  ) async => users[uid] = users[uid]!.copyWith(addresses: addresses);

  @override
  Future<void> submitBusinessDetails(
    String uid, {
    required String businessName,
    required String? gstin,
    required String businessAddress,
    required String businessDocUrl,
    bool resubmitting = false,
  }) async {
    final error = submitError;
    if (error != null) throw error;
    submissions.add((uid: uid, resubmitting: resubmitting));
    users[uid] = users[uid]!.copyWith(
      businessName: businessName,
      gstin: gstin,
      businessAddress: businessAddress,
      businessDocUrl: businessDocUrl,
      wholesaleApprovalStatus: resubmitting
          ? WholesaleApprovalStatus.pending
          : null,
    );
  }

  /// When set, sending business details fails with it.
  Object? submitError;
  final List<({String uid, bool resubmitting})> submissions = [];
}

/// Records uploads instead of sending them to Cloud Storage.
class FakeStorageService extends Fake implements StorageService {
  final List<({String path, int bytes, String? contentType})> uploads = [];
  Object? error;

  @override
  Future<String> uploadBytes({
    required String path,
    required Uint8List bytes,
    String? contentType,
  }) async {
    final failure = error;
    if (failure != null) throw failure;
    uploads.add((path: path, bytes: bytes.length, contentType: contentType));
    return 'https://storage.test/$path';
  }
}

/// A single circular zone, like the real one: everything within
/// [radiusDegrees] of the store is serviceable.
class FakeServiceabilityService extends Fake implements ServiceabilityService {
  static const store = MapPoint(26.8801016, 75.785066);

  double radiusDegrees = 0.04;
  Object? error;
  final List<MapPoint> checked = [];

  @override
  Future<ServiceabilityResult> check({
    required double lat,
    required double lng,
  }) async {
    final failure = error;
    if (failure != null) throw failure;
    checked.add(MapPoint(lat, lng));
    final inside =
        (lat - store.lat).abs() <= radiusDegrees &&
        (lng - store.lng).abs() <= radiusDegrees;
    return ServiceabilityResult(
      serviceable: inside,
      zoneId: inside ? 'mahesh-nagar' : null,
      storeId: inside ? 'store-mahesh-nagar' : null,
    );
  }
}

class FakeLaunchInterestRepository extends Fake
    implements LaunchInterestRepository {
  final List<({String userId, String phone, double lat, double lng})> requests =
      [];

  @override
  Future<void> register({
    required String userId,
    required String phone,
    required double lat,
    required double lng,
  }) async {
    requests.add((userId: userId, phone: phone, lat: lat, lng: lng));
  }
}

class FakeLocationService implements LocationService {
  MapPoint? gpsPosition = FakeServiceabilityService.store;
  LocationFailure? gpsFailure;
  final Map<String, MapPoint> places = {};

  @override
  Future<MapPoint> currentPosition() async {
    final failure = gpsFailure;
    if (failure != null) throw LocationException(failure);
    return gpsPosition!;
  }

  @override
  Future<PlaceDescription?> describe(MapPoint point) async =>
      const PlaceDescription(
        area: '80 Feet Road, Mahesh Nagar',
        city: 'Jaipur',
        pincode: '302015',
      );

  @override
  Future<MapPoint?> search(String query) async => places[query];
}

/// Somewhere well outside the fake zone (roughly Delhi).
const farAway = MapPoint(28.6139, 77.209);

AddressModel savedAddress({
  String id = 'a1',
  String label = 'Home',
  MapPoint at = FakeServiceabilityService.store,
}) => AddressModel(
  id: id,
  label: label,
  line1: '12 Shanti Path',
  line2: 'Mahesh Nagar',
  city: 'Jaipur',
  pincode: '302015',
  lat: at.lat,
  lng: at.lng,
);

/// Everything the app talks to, replaced with fakes.
/// Records which accounts this phone was registered for pushes on.
class FakePushRegistrar implements PushRegistrar {
  final List<String> registered = [];
  final List<String> unregistered = [];

  @override
  Future<void> register(String accountId) async => registered.add(accountId);

  @override
  Future<void> unregister(String accountId) async =>
      unregistered.add(accountId);
}

class TestBackend {
  TestBackend({User? signedInAs})
    : auth = FakeAuthService(signedInAs: signedInAs);

  final FakeAuthService auth;

  /// Which app is under test; the Customer App unless a test says otherwise.
  BuyerAppConfig config = BuyerAppConfig.customer;
  final users = FakeUserRepository();
  final storage = FakeStorageService();
  final push = FakePushRegistrar();

  /// What the file picker hands back; null means the user cancelled.
  PickedDocument? pickedDocument;
  final serviceability = FakeServiceabilityService();
  final launchInterest = FakeLaunchInterestRepository();
  final location = FakeLocationService();
  final categories = FakeCategoryRepository();
  final products = FakeProductRepository();
  final banners = FakeBannerRepository();
  final carts = FakeCartRepository();
  final prices = FakePriceResolverService();
  final settings = FakeSettingsRepository();
  final zones = FakeZoneRepository();
  final coupons = FakeCouponRepository();
  final deliveries = FakeDeliveryRepository();

  /// Numbers the app tried to dial; [canDial] is what the dialler reports.
  final List<String> dialled = [];
  bool canDial = true;
  late final orders = FakeOrderRepository(
    prices: prices,
    carts: carts,
    settings: settings,
    coupons: coupons,
  );

  /// Puts a customer with the given saved addresses in the user store and
  /// returns the signed-in user to start the app with.
  static TestBackend withCustomer({
    List<AddressModel> addresses = const [],
    AccountType accountType = AccountType.customer,
  }) {
    final backend = TestBackend(signedInAs: FakeUser('uid-1', '+919876543210'));
    backend.users.users['uid-1'] = UserModel(
      uid: 'uid-1',
      phone: '+919876543210',
      accountType: accountType,
      wholesaleApprovalStatus: accountType == AccountType.wholesaler
          ? WholesaleApprovalStatus.approved
          : null,
      addresses: addresses,
    );
    return backend;
  }
}

/// A wholesaler signed in to the Wholesaler App, with business details on
/// file unless [withDetails] is false.
TestBackend wholesalerBackend({
  WholesaleApprovalStatus status = WholesaleApprovalStatus.approved,
  bool withDetails = true,
  List<AddressModel> addresses = const [],
  String? rejectionReason,
}) {
  final backend = TestBackend(signedInAs: FakeUser('uid-1', '+919876543210'))
    ..config = BuyerAppConfig.wholesaler;
  backend.users.users['uid-1'] = UserModel(
    uid: 'uid-1',
    phone: '+919876543210',
    accountType: AccountType.wholesaler,
    wholesaleApprovalStatus: status,
    businessName: withDetails ? 'Sharma Kirana Store' : null,
    gstin: withDetails ? '08ABCDE1234F1Z5' : null,
    businessAddress: withDetails ? '12 Shanti Path, Jaipur' : null,
    businessDocUrl: withDetails ? 'https://storage.test/old-licence.pdf' : null,
    rejectionReason: rejectionReason,
    addresses: addresses,
  );
  // What the server resolves for an approved wholesaler.
  backend.prices.prices = const {
    'atta-5kg': ResolvedPrice(mrp: 250, finalPrice: 200, minQty: 12),
    'maida-1kg': ResolvedPrice(mrp: 52, finalPrice: 42),
    'basmati-5kg': ResolvedPrice(mrp: 650, finalPrice: 520, minQty: 6),
    'soap-4': ResolvedPrice(mrp: 180, finalPrice: 144, minQty: 24),
    'shampoo-340': ResolvedPrice(mrp: 250, finalPrice: 200, minQty: 24),
  };
  return backend;
}

/// Starts the whole app on a phone-sized screen against [backend].
Future<void> pumpApp(WidgetTester tester, TestBackend backend) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        buyerConfigProvider.overrideWithValue(backend.config),
        authServiceProvider.overrideWithValue(backend.auth),
        userRepositoryProvider.overrideWithValue(backend.users),
        storageServiceProvider.overrideWithValue(backend.storage),
        pushRegistrarProvider.overrideWithValue(backend.push),
        documentPickerProvider.overrideWithValue(
          () async => backend.pickedDocument,
        ),
        serviceabilityServiceProvider.overrideWithValue(backend.serviceability),
        launchInterestRepositoryProvider.overrideWithValue(
          backend.launchInterest,
        ),
        locationServiceProvider.overrideWithValue(backend.location),
        categoryRepositoryProvider.overrideWithValue(backend.categories),
        productRepositoryProvider.overrideWithValue(backend.products),
        bannerRepositoryProvider.overrideWithValue(backend.banners),
        cartRepositoryProvider.overrideWithValue(backend.carts),
        priceResolverServiceProvider.overrideWithValue(backend.prices),
        settingsRepositoryProvider.overrideWithValue(backend.settings),
        zoneRepositoryProvider.overrideWithValue(backend.zones),
        orderRepositoryProvider.overrideWithValue(backend.orders),
        couponRepositoryProvider.overrideWithValue(backend.coupons),
        deliveryRepositoryProvider.overrideWithValue(backend.deliveries),
        dialerProvider.overrideWithValue((phone) async {
          backend.dialled.add(phone);
          return backend.canDial;
        }),
        trackingMapBuilderProvider.overrideWithValue(
          ({required destination, partner}) => Text(
            partner == null
                ? 'tracking map'
                : 'tracking map, partner@'
                      '${partner.lat.toStringAsFixed(2)},'
                      '${partner.lng.toStringAsFixed(2)}',
          ),
        ),
        clockProvider.overrideWithValue(() => testNow),
        // A real map needs the Google Maps platform view; show where it is
        // centred instead.
        deliveryMapBuilderProvider.overrideWithValue(
          ({required center, required onCenterChanged}) => Text(
            'map@${center.lat.toStringAsFixed(4)},'
            '${center.lng.toStringAsFixed(4)}',
          ),
        ),
      ],
      child: const BuyerApp(),
    ),
  );
  await settle(tester);
}

/// Lets fake futures, route transitions, and snack bars finish. The app
/// shows spinners while it works, so `pumpAndSettle` would never return.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

/// Scrolls [finder] into view, then taps it. Rows and lists in the app
/// scroll, and the test font is wider than a real one, so a target can
/// start off-screen.
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settle(tester);
}
