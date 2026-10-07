import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:theMart_shared/the_mart_shared.dart';
import 'package:the_mart_delivery/src/app.dart';
import 'package:the_mart_delivery/src/location/partner_location.dart';
import 'package:the_mart_delivery/src/providers.dart';
import 'package:the_mart_delivery/src/session/push_registrar.dart';

/// The moment every test runs at: Wednesday 7 October 2026, midday.
final testNow = DateTime(2026, 10, 7, 12);

class FakeUser extends Fake implements User {
  FakeUser(this.uid, this.phoneNumber);

  @override
  final String uid;

  @override
  final String? phoneNumber;
}

class _FakeUserCredential extends Fake implements UserCredential {}

/// A request the backend refused, with the reason it gave.
class Refused extends FirebaseFunctionsException {
  Refused(String message, {super.code = 'failed-precondition'})
    : super(message: message);
}

/// One delivery as the fake backend holds it.
class TestDelivery {
  TestDelivery({
    required this.id,
    this.orderId = 'order-abc123',
    this.status = DeliveryStatus.assigned,
    this.earning = 35,
    this.cashToCollect = 455,
    this.dropAddress = '12 Shanti Path, Jaipur, 302017',
    this.createdAt,
    this.deliveredAt,
  });

  final String id;
  final String orderId;
  DeliveryStatus status;
  final double earning;
  final double cashToCollect;
  final String dropAddress;
  final DateTime? createdAt;
  DateTime? deliveredAt;
  GeoPoint? currentLocation;

  DeliveryModel toModel() => DeliveryModel(
    id: id,
    orderId: orderId,
    partnerId: TestBackend.uid,
    userId: 'buyer-1',
    partnerName: 'Ravi Kumar',
    status: status,
    earning: earning,
    distanceKm: 2.1,
    cashToCollect: cashToCollect,
    itemCount: 3,
    storeName: 'Mahesh Nagar Store',
    storeAddress: '92, 80 Feet Rd, Mahesh Nagar',
    storeLocation: const GeoPoint(26.88, 75.785),
    dropAddress: dropAddress,
    dropLocation: const GeoPoint(26.9, 75.79),
    customerName: 'Asha',
    customerPhone: '+919876543210',
    currentLocation: currentLocation,
    createdAt: createdAt ?? testNow,
    deliveredAt: deliveredAt,
  );
}

/// Everything the app talks to, held in memory, behaving the way the real
/// backend does: the partner document, their deliveries, and the Cloud
/// Functions that move them on.
class TestBackend {
  TestBackend({
    bool signedIn = true,
    bool registered = true,
    String kycStatus = 'approved',
    bool withKyc = true,
  }) : auth = FakeAuthService(
         signedInAs: signedIn ? FakeUser(uid, phone) : null,
       ) {
    if (registered) {
      partnerDoc = {
        'name': withKyc ? 'Ravi Kumar' : '',
        'phone': phone,
        'kycStatus': kycStatus,
        if (withKyc) ...{
          'vehicleType': 'bike',
          'vehicleNumber': 'RJ14 AB 1234',
          'kycDocs': {
            'idProofUrl': 'https://storage.test/id.jpg',
            'vehicleDocUrl': 'https://storage.test/licence.jpg',
          },
          'bank': {
            'accountHolder': 'Ravi Kumar',
            'accountNumber': '123456789012',
            'ifsc': 'SBIN0001234',
          },
        },
      };
    }
  }

  static const uid = 'p1';
  static const phone = '+919999900003';

  final FakeAuthService auth;
  final _changes = StreamController<void>.broadcast(sync: true);

  /// `deliveryPartners/p1`, or null before the partner registers.
  Map<String, dynamic>? partnerDoc;
  final List<TestDelivery> deliveries = [];
  final List<WithdrawalModel> withdrawals = [];
  String? supportPhone;

  /// The code the buyer would read out.
  String handoverCode = '4821';

  /// What the order behind a delivery holds, for the pickup checklist.
  List<OrderItem> orderItems = const [
    OrderItem(
      productId: 'p-atta',
      name: 'Whole Wheat Atta',
      qty: 2,
      mrp: 250,
      unitPrice: 212.5,
    ),
    OrderItem(
      productId: 'p-milk',
      name: 'Toned Milk',
      qty: 1,
      mrp: 30,
      unitPrice: 30,
    ),
  ];

  // What the app did.
  final List<String> calls = [];
  final List<({String path, String? contentType})> uploads = [];
  final List<Uri> opened = [];
  final List<GeoPoint> partnerLocations = [];
  final List<String> pushRegistered = [];
  final List<String> pushUnregistered = [];
  bool? kycResubmitted;

  // How the device behaves.
  bool canOpenLinks = true;
  GeoPoint here = const GeoPoint(26.881, 75.786);
  LocationException? locationError;
  final positions = StreamController<GeoPoint>.broadcast(sync: true);
  int positionListeners = 0;
  PickedDocument? pickedDocument = PickedDocument(
    name: 'document.jpg',
    bytes: Uint8List(1024),
    contentType: 'image/jpeg',
  );

  /// When set, the next Cloud Function call fails with it, once.
  Object? nextError;

  DeliveryPartnerModel? get partner => partnerDoc == null
      ? null
      : DeliveryPartnerModel.fromMap(uid, partnerDoc!);

  void notify() => _changes.add(null);

  /// Changes the partner document from the server's side, as an admin
  /// approving or rejecting the partner does.
  void updatePartner(Map<String, dynamic> changes) {
    partnerDoc!.addAll(changes);
    notify();
  }

  /// Offers the partner an order, as the backend does.
  TestDelivery offer({String id = 'd1', DateTime? createdAt}) {
    final delivery = TestDelivery(id: id, createdAt: createdAt);
    deliveries.insert(0, delivery);
    partnerDoc!['activeDeliveryId'] = id;
    notify();
    return delivery;
  }

  /// A stream of [read], now and after every change.
  Stream<T> live<T>(T Function() read) {
    late final StreamController<T> controller;
    StreamSubscription<void>? changes;
    // A controller whose cancel completes at once: under the test clock a
    // cancel future from an async* stream never completes.
    controller = StreamController<T>(
      onListen: () {
        controller.add(read());
        changes = _changes.stream.listen((_) => controller.add(read()));
      },
      onCancel: () {
        changes?.cancel();
      },
    );
    return controller.stream;
  }

  void throwIfTold() {
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
  }
}

/// Phone sign-in without Firebase: any number gets a code "sent", and only
/// [correctCode] verifies.
class FakeAuthService extends Fake implements AuthService {
  FakeAuthService({User? signedInAs}) : _current = signedInAs;

  final _changes = StreamController<User?>.broadcast();
  User? _current;

  String correctCode = '123456';
  final List<String> codesSentTo = [];
  bool signedOut = false;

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
    _emit(FakeUser(TestBackend.uid, codesSentTo.last));
    return _FakeUserCredential();
  }

  @override
  Future<void> signOut() async {
    signedOut = true;
    _emit(null);
  }
}

class FakePartnerRepository extends Fake implements DeliveryPartnerRepository {
  FakePartnerRepository(this._backend);

  final TestBackend _backend;

  @override
  Future<DeliveryPartnerModel?> get(String id) async => _backend.partner;

  @override
  Stream<DeliveryPartnerModel?> watch(String id) =>
      _backend.live(() => _backend.partner);

  @override
  Future<void> set(String id, DeliveryPartnerModel value) async {
    _backend.partnerDoc = value.toMap();
    _backend.notify();
  }

  @override
  Future<void> submitKyc(
    String partnerId, {
    required String name,
    required String vehicleType,
    required String? vehicleNumber,
    required String idProofUrl,
    required String? vehicleDocUrl,
    required PartnerBankDetails bank,
    bool resubmitting = false,
  }) async {
    _backend.throwIfTold();
    _backend.kycResubmitted = resubmitting;
    _backend.updatePartner({
      'name': name,
      'vehicleType': vehicleType,
      'vehicleNumber': vehicleNumber,
      'kycDocs': {'idProofUrl': idProofUrl, 'vehicleDocUrl': vehicleDocUrl},
      'bank': bank.toMap(),
      if (resubmitting) 'kycStatus': 'pending',
    });
  }

  @override
  Future<void> updateLocation(String partnerId, GeoPoint location) async {
    _backend.partnerLocations.add(location);
    _backend.partnerDoc!['currentLocation'] = location;
  }
}

class FakeDeliveryRepository extends Fake implements DeliveryRepository {
  FakeDeliveryRepository(this._backend);

  final TestBackend _backend;

  @override
  Stream<List<DeliveryModel>> watchForPartner(String partnerId) =>
      _backend.live(
        () => [for (final delivery in _backend.deliveries) delivery.toModel()],
      );

  @override
  Future<void> updateLocation(String deliveryId, GeoPoint location) async {
    _backend.deliveries
            .firstWhere((delivery) => delivery.id == deliveryId)
            .currentLocation =
        location;
  }
}

/// The Cloud Functions, doing to the fake data what the real ones do.
class FakeDeliveryService extends Fake implements DeliveryService {
  FakeDeliveryService(this._backend);

  final TestBackend _backend;

  TestDelivery _find(String id) =>
      _backend.deliveries.firstWhere((delivery) => delivery.id == id);

  @override
  Future<void> goOnline({required double lat, required double lng}) async {
    _backend.calls.add('goOnline@$lat,$lng');
    _backend.throwIfTold();
    _backend.updatePartner({
      'isOnline': true,
      'currentLocation': GeoPoint(lat, lng),
    });
  }

  @override
  Future<void> goOffline() async {
    _backend.calls.add('goOffline');
    _backend.throwIfTold();
    _backend.updatePartner({'isOnline': false});
  }

  @override
  Future<void> accept(String deliveryId) async {
    _backend.calls.add('accept:$deliveryId');
    _backend.throwIfTold();
    _find(deliveryId).status = DeliveryStatus.accepted;
    _backend.notify();
  }

  @override
  Future<void> reject(String deliveryId) async {
    _backend.calls.add('reject:$deliveryId');
    _backend.throwIfTold();
    _find(deliveryId).status = DeliveryStatus.rejected;
    _backend.updatePartner({'activeDeliveryId': null});
  }

  @override
  Future<void> markPickedUp(String deliveryId) async {
    _backend.calls.add('pickedUp:$deliveryId');
    _backend.throwIfTold();
    _find(deliveryId).status = DeliveryStatus.pickedUp;
    _backend.notify();
  }

  @override
  Future<void> deliver(String deliveryId, {required String code}) async {
    _backend.calls.add('deliver:$deliveryId:$code');
    _backend.throwIfTold();
    if (code != _backend.handoverCode) {
      throw Refused(
        'That code is not correct. 4 tries left.',
        code: 'invalid-argument',
      );
    }
    final delivery = _find(deliveryId)
      ..status = DeliveryStatus.delivered
      ..deliveredAt = testNow;
    final partner = _backend.partner!;
    _backend.updatePartner({
      'activeDeliveryId': null,
      'balance': partner.balance + delivery.earning,
      'cashInHand': partner.cashInHand + delivery.cashToCollect,
      'deliveredCount': partner.deliveredCount + 1,
    });
  }

  @override
  Future<double> requestWithdrawal(int amount) async {
    _backend.calls.add('withdraw:$amount');
    _backend.throwIfTold();
    final balance = _backend.partner!.balance - amount;
    _backend.withdrawals.insert(
      0,
      WithdrawalModel(
        id: 'w${_backend.withdrawals.length + 1}',
        partnerId: TestBackend.uid,
        amount: amount.toDouble(),
        createdAt: testNow,
      ),
    );
    _backend.updatePartner({'balance': balance});
    return balance;
  }
}

class FakeOrderRepository extends Fake implements OrderRepository {
  FakeOrderRepository(this._backend);

  final TestBackend _backend;

  @override
  Stream<OrderModel?> watch(String id) => _backend.live(
    () => OrderModel(
      id: id,
      userId: 'buyer-1',
      accountTypeAtOrder: AccountType.customer,
      items: _backend.orderItems,
      status: OrderStatus.confirmed,
      totals: const OrderTotals(itemTotal: 455, grandTotal: 455),
    ),
  );
}

class FakeWithdrawalRepository extends Fake implements WithdrawalRepository {
  FakeWithdrawalRepository(this._backend);

  final TestBackend _backend;

  @override
  Stream<List<WithdrawalModel>> watchForPartner(String partnerId) =>
      _backend.live(() => [..._backend.withdrawals]);
}

class FakeSettingsRepository extends Fake implements SettingsRepository {
  FakeSettingsRepository(this._backend);

  final TestBackend _backend;

  @override
  Stream<String?> watchSupportPhone() =>
      _backend.live(() => _backend.supportPhone);
}

class FakeStorageService extends Fake implements StorageService {
  FakeStorageService(this._backend);

  final TestBackend _backend;

  @override
  Future<String> uploadBytes({
    required String path,
    required Uint8List bytes,
    String? contentType,
  }) async {
    _backend.uploads.add((path: path, contentType: contentType));
    return 'https://storage.test/$path';
  }
}

class FakePushRegistrar implements PushRegistrar {
  FakePushRegistrar(this._backend);

  final TestBackend _backend;

  @override
  Future<void> register(String partnerId) async =>
      _backend.pushRegistered.add(partnerId);

  @override
  Future<void> unregister(String partnerId) async =>
      _backend.pushUnregistered.add(partnerId);
}

class FakeLocationService implements PartnerLocationService {
  FakeLocationService(this._backend);

  final TestBackend _backend;

  @override
  Future<GeoPoint> current() async {
    final error = _backend.locationError;
    if (error != null) throw error;
    return _backend.here;
  }

  @override
  Stream<GeoPoint> watch() {
    late final StreamController<GeoPoint> controller;
    StreamSubscription<GeoPoint>? positions;
    controller = StreamController<GeoPoint>(
      onListen: () {
        _backend.positionListeners++;
        positions = _backend.positions.stream.listen(controller.add);
      },
      onCancel: () {
        _backend.positionListeners--;
        positions?.cancel();
      },
    );
    return controller.stream;
  }
}

/// Runs the whole app against [backend], on a phone-sized screen.
Future<void> pumpApp(WidgetTester tester, TestBackend backend) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authServiceProvider.overrideWithValue(backend.auth),
        partnerRepositoryProvider.overrideWithValue(
          FakePartnerRepository(backend),
        ),
        deliveryRepositoryProvider.overrideWithValue(
          FakeDeliveryRepository(backend),
        ),
        deliveryServiceProvider.overrideWithValue(FakeDeliveryService(backend)),
        orderRepositoryProvider.overrideWithValue(FakeOrderRepository(backend)),
        withdrawalRepositoryProvider.overrideWithValue(
          FakeWithdrawalRepository(backend),
        ),
        settingsRepositoryProvider.overrideWithValue(
          FakeSettingsRepository(backend),
        ),
        storageServiceProvider.overrideWithValue(FakeStorageService(backend)),
        documentPickerProvider.overrideWithValue(
          () async => backend.pickedDocument,
        ),
        pushRegistrarProvider.overrideWithValue(FakePushRegistrar(backend)),
        locationServiceProvider.overrideWithValue(FakeLocationService(backend)),
        clockProvider.overrideWithValue(() => testNow),
        launcherProvider.overrideWithValue((uri) async {
          backend.opened.add(uri);
          return backend.canOpenLinks;
        }),
        partnerMapBuilderProvider.overrideWithValue(
          ({me, store, drop}) => Text(
            [
              'map',
              if (me != null) 'me@${me.latitude},${me.longitude}',
              if (store != null) 'store',
              if (drop != null) 'drop',
            ].join(' '),
          ),
        ),
      ],
      child: const PartnerApp(),
    ),
  );
  await settle(tester);
}

/// Lets streams, futures, and short animations finish. `pumpAndSettle`
/// cannot be used: spinners and countdowns never settle.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

/// Scrolls [finder] into view, then taps it. The scroll is left to come to
/// rest first: a list ignores taps while it is still moving.
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await settle(tester);
  await tester.tap(finder);
  await settle(tester);
}
