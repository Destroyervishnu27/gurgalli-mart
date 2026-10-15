import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_admin/src/app.dart';
import 'package:gurgalli_admin/src/providers.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

/// The moment every test runs at: Wednesday 7 October 2026, midday.
final testNow = DateTime(2026, 10, 7, 12);

class FakeUser extends Fake implements User {
  FakeUser(this.email);

  @override
  String get uid => 'uid-$email';

  @override
  final String? email;
}

class _FakeUserCredential extends Fake implements UserCredential {}

/// A request the backend refused, with the reason it gave.
class Refused extends FirebaseFunctionsException {
  Refused(String message, {super.code = 'failed-precondition'})
    : super(message: message);
}

/// Everything the panel talks to, held in memory.
class TestBackend {
  TestBackend({bool signedIn = true})
    : auth = FakeAuthService(signedIn: signedIn);

  final FakeAuthService auth;
  final _changes = StreamController<void>.broadcast(sync: true);

  final List<ProductModel> products = [
    const ProductModel(
      id: 'atta',
      name: 'Whole Wheat Atta',
      category: 'grocery',
      subCategory: 'flour',
      packSize: '5 kg',
      stock: 40,
      reorderLevel: 10,
    ),
    const ProductModel(
      id: 'milk',
      name: 'Toned Milk',
      category: 'dairy',
      packSize: '500 ml',
      stock: 4,
      reorderLevel: 10,
    ),
    const ProductModel(id: 'salt', name: 'Salt', category: 'grocery'),
  ];
  final Map<String, ProductPricingModel> pricing = {
    'atta': const ProductPricingModel(
      purchasePrice: 160,
      mrp: 250,
      discountValue: 15,
      wholesalePrice: 180,
      wholesaleMinQty: 12,
    ),
    'milk': const ProductPricingModel(
      mrp: 30,
      discountType: DiscountType.fixed,
      discountValue: 2,
      wholesalePrice: 26,
    ),
  };
  final List<CategoryModel> categories = [
    const CategoryModel(id: 'grocery', name: 'Grocery & Staples'),
    const CategoryModel(id: 'dairy', name: 'Dairy'),
    const CategoryModel(id: 'flour', name: 'Atta & Flour', parentId: 'grocery'),
    const CategoryModel(id: 'empty', name: 'Snacks'),
  ];
  final List<OrderModel> orders = [];
  final List<UserModel> users = [
    const UserModel(
      uid: 'asha',
      phone: '+919876543210',
      name: 'Asha',
      accountType: AccountType.customer,
    ),
    const UserModel(
      uid: 'sharma',
      phone: '+919876500001',
      name: 'R. Sharma',
      accountType: AccountType.wholesaler,
      wholesaleApprovalStatus: WholesaleApprovalStatus.pending,
      businessName: 'Sharma Kirana',
      gstin: '08ABCDE1234F1Z5',
      businessAddress: '12 Shanti Path, Jaipur',
      businessDocUrl: 'https://storage.test/sharma.pdf',
    ),
    const UserModel(
      uid: 'gupta',
      phone: '+919876500002',
      name: 'Gupta',
      accountType: AccountType.wholesaler,
      wholesaleApprovalStatus: WholesaleApprovalStatus.pending,
    ),
  ];
  final List<DeliveryPartnerModel> partners = [
    const DeliveryPartnerModel(
      id: 'ravi',
      name: 'Ravi Kumar',
      phone: '+919999900003',
      kycStatus: KycStatus.approved,
      vehicleType: 'scooter',
      vehicleNumber: 'RJ14 AB 1234',
      idProofUrl: 'https://storage.test/ravi-id.jpg',
      bank: PartnerBankDetails(
        accountHolder: 'Ravi Kumar',
        accountNumber: '123456789012',
        ifsc: 'SBIN0001234',
      ),
      isOnline: true,
      balance: 52,
      cashInHand: 459.5,
      deliveredCount: 2,
    ),
    const DeliveryPartnerModel(
      id: 'meena',
      name: 'Meena',
      phone: '+919999900004',
      vehicleType: 'bicycle',
      idProofUrl: 'https://storage.test/meena-id.jpg',
      bank: PartnerBankDetails(
        accountHolder: 'Meena',
        accountNumber: '987654321098',
        ifsc: 'HDFC0000123',
      ),
    ),
  ];
  final List<WithdrawalModel> withdrawals = [];
  final List<ZoneModel> zones = [
    const ZoneModel(
      id: 'mahesh-nagar',
      name: 'Mahesh Nagar Zone',
      storeId: 'Mahesh Nagar DS',
      storeAddress: '92, 80 Feet Rd',
      centerLat: 26.8801,
      centerLng: 75.7851,
      radiusKm: 5,
    ),
  ];
  final List<CouponModel> coupons = [
    const CouponModel(
      id: 'c1',
      code: 'WELCOME50',
      type: DiscountType.fixed,
      value: 50,
      minOrderValue: 300,
      usedCount: 3,
    ),
  ];
  CheckoutSettings checkout = const CheckoutSettings(deliveryFee: 20);
  ({double basePay, double perKmPay}) partnerPay = (basePay: 25, perKmPay: 5);
  String? supportPhone;

  // What the panel did.
  final List<String> calls = [];
  final List<({String path, String? contentType})> uploads = [];
  final List<Uri> opened = [];

  // How the device behaves.
  PickedDocument? pickedDocument = PickedDocument(
    name: 'photo.jpg',
    bytes: Uint8List(1024),
    contentType: 'image/jpeg',
  );

  /// When set, the next Cloud Function or save fails with it, once.
  Object? nextError;

  void notify() => _changes.add(null);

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

  /// Adds an order as the backend would have confirmed it.
  OrderModel addOrder({
    required String id,
    String userId = 'asha',
    AccountType type = AccountType.customer,
    OrderStatus status = OrderStatus.confirmed,
    double total = 232.5,
    String? partnerId,
    FulfilmentType fulfilment = FulfilmentType.homeDelivery,
    DateTime? createdAt,
    List<OrderItem>? items,
  }) {
    final order = OrderModel(
      id: id,
      userId: userId,
      accountTypeAtOrder: type,
      status: status,
      fulfilmentType: fulfilment,
      address: fulfilment == FulfilmentType.homeDelivery
          ? const AddressModel(
              id: 'a1',
              label: 'Home',
              line1: '12 Shanti Path',
              city: 'Jaipur',
              pincode: '302017',
              lat: 26.88,
              lng: 75.79,
            )
          : null,
      deliveryPartnerId: partnerId,
      items:
          items ??
          const [
            OrderItem(
              productId: 'atta',
              name: 'Whole Wheat Atta',
              qty: 1,
              mrp: 250,
              unitPrice: 212.5,
            ),
          ],
      totals: OrderTotals(
        itemTotal: total - 20,
        deliveryFee: 20,
        grandTotal: total,
      ),
      createdAt: createdAt ?? testNow.subtract(const Duration(hours: 1)),
    );
    orders.insert(0, order);
    return order;
  }

  void replaceOrder(String id, OrderModel Function(OrderModel order) change) {
    final index = orders.indexWhere((order) => order.id == id);
    orders[index] = change(orders[index]);
    notify();
  }
}

OrderModel _copy(
  OrderModel order, {
  OrderStatus? status,
  String? partnerId,
  String? cancelMessage,
}) => OrderModel(
  id: order.id,
  userId: order.userId,
  accountTypeAtOrder: order.accountTypeAtOrder,
  items: order.items,
  status: status ?? order.status,
  fulfilmentType: order.fulfilmentType,
  address: order.address,
  deliveryPartnerId: partnerId ?? order.deliveryPartnerId,
  cancelMessage: cancelMessage ?? order.cancelMessage,
  totals: order.totals,
  createdAt: order.createdAt,
);

/// Email sign-in without Firebase. Only [adminEmail] is an admin.
class FakeAuthService extends Fake implements AuthService {
  FakeAuthService({required bool signedIn})
    : _current = signedIn ? FakeUser(adminEmail) : null;

  static const adminEmail = 'owner@gurgallimart.test';
  static const staffEmail = 'staff@gurgallimart.test';
  static const password = 'correct-horse';

  final _changes = StreamController<User?>.broadcast();
  User? _current;
  final List<String> resetsSentTo = [];
  bool signedOut = false;

  @override
  User? get currentUser => _current;

  @override
  Stream<User?> get authStateChanges async* {
    yield _current;
    yield* _changes.stream;
  }

  @override
  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    if (password != FakeAuthService.password ||
        (email != adminEmail && email != staffEmail)) {
      throw FirebaseAuthException(code: 'invalid-credential');
    }
    _current = FakeUser(email);
    _changes.add(_current);
    return _FakeUserCredential();
  }

  @override
  Future<void> sendPasswordReset(String email) async => resetsSentTo.add(email);

  @override
  Future<bool> isAdmin({bool refresh = false}) async =>
      _current?.email == adminEmail;

  @override
  Future<void> signOut() async {
    signedOut = true;
    _current = null;
    _changes.add(null);
  }
}

class FakeAdminService extends Fake implements AdminService {
  FakeAdminService(this._backend);

  final TestBackend _backend;

  @override
  Future<void> reviewWholesaler(
    String uid, {
    required bool approve,
    String? reason,
  }) async {
    _backend.calls.add('reviewWholesaler:$uid:$approve:${reason ?? ''}');
    _backend.throwIfTold();
    final index = _backend.users.indexWhere((user) => user.uid == uid);
    _backend.users[index] = _backend.users[index].copyWith(
      wholesaleApprovalStatus: approve
          ? WholesaleApprovalStatus.approved
          : WholesaleApprovalStatus.rejected,
    );
    _backend.notify();
  }

  @override
  Future<void> reviewDeliveryPartner(
    String partnerId, {
    required bool approve,
    String? reason,
  }) async {
    _backend.calls.add('reviewPartner:$partnerId:$approve:${reason ?? ''}');
    _backend.throwIfTold();
    final index = _backend.partners.indexWhere((p) => p.id == partnerId);
    _backend.partners[index] = _backend.partners[index].copyWith(
      kycStatus: approve ? KycStatus.approved : KycStatus.rejected,
    );
    _backend.notify();
  }

  @override
  Future<void> assignDelivery({
    required String orderId,
    required String partnerId,
  }) async {
    _backend.calls.add('assign:$orderId:$partnerId');
    _backend.throwIfTold();
    _backend.replaceOrder(
      orderId,
      (order) => _copy(order, partnerId: partnerId),
    );
  }

  @override
  Future<void> cancelOrder(String orderId, {required String reason}) async {
    _backend.calls.add('cancel:$orderId:$reason');
    _backend.throwIfTold();
    _backend.replaceOrder(
      orderId,
      (order) =>
          _copy(order, status: OrderStatus.cancelled, cancelMessage: reason),
    );
  }

  @override
  Future<void> completePickup(String orderId, {required String code}) async {
    _backend.calls.add('completePickup:$orderId:$code');
    _backend.throwIfTold();
    _backend.replaceOrder(
      orderId,
      (order) => _copy(order, status: OrderStatus.delivered),
    );
  }

  @override
  Future<void> refundOrder(
    String orderId, {
    required String reason,
    double? amount,
  }) async {
    _backend.calls.add('refund:$orderId:$reason');
    _backend.throwIfTold();
    _backend.replaceOrder(
      orderId,
      (order) => _copy(order, status: OrderStatus.refunded),
    );
  }
}

class FakeProductRepository extends Fake implements ProductRepository {
  FakeProductRepository(this._backend);

  final TestBackend _backend;

  @override
  Stream<List<ProductModel>> watchAll() =>
      _backend.live(() => [..._backend.products]);

  @override
  Future<ProductPricingModel?> getPricing(String productId) async =>
      _backend.pricing[productId];

  @override
  String newId() => 'new-product';

  @override
  Future<void> save(ProductModel product, ProductPricingModel pricing) async {
    _backend.throwIfTold();
    _backend.calls.add('saveProduct:${product.id}');
    _backend.products
      ..removeWhere((existing) => existing.id == product.id)
      ..add(product);
    _backend.pricing[product.id] = pricing;
    _backend.notify();
  }

  @override
  Future<void> delete(String productId) async {
    _backend.calls.add('deleteProduct:$productId');
    _backend.products.removeWhere((product) => product.id == productId);
    _backend.pricing.remove(productId);
    _backend.notify();
  }

  @override
  Future<void> setStock(
    String productId, {
    required int stock,
    required int reorderLevel,
  }) async {
    _backend.throwIfTold();
    _backend.calls.add('setStock:$productId:$stock:$reorderLevel');
    final index = _backend.products.indexWhere((p) => p.id == productId);
    final old = _backend.products[index];
    _backend.products[index] = ProductModel(
      id: old.id,
      name: old.name,
      category: old.category,
      subCategory: old.subCategory,
      packSize: old.packSize,
      stock: stock,
      reorderLevel: reorderLevel,
    );
    _backend.notify();
  }
}

class FakeCategoryRepository extends Fake implements CategoryRepository {
  FakeCategoryRepository(this._backend);

  final TestBackend _backend;

  @override
  Stream<List<CategoryModel>> watchAll() =>
      _backend.live(() => [..._backend.categories]);

  @override
  Future<void> add(String name, {String? parentId}) async {
    _backend.calls.add('addCategory:$name:${parentId ?? ''}');
    _backend.categories.add(
      CategoryModel(
        id: name.toLowerCase().replaceAll(' ', '-'),
        name: name,
        parentId: parentId,
      ),
    );
    _backend.notify();
  }

  @override
  Future<void> rename(String id, String name) async {
    _backend.calls.add('renameCategory:$id:$name');
    final index = _backend.categories.indexWhere((c) => c.id == id);
    _backend.categories[index] = CategoryModel(
      id: id,
      name: name,
      parentId: _backend.categories[index].parentId,
    );
    _backend.notify();
  }

  @override
  Future<void> delete(String id) async {
    _backend.calls.add('deleteCategory:$id');
    _backend.categories.removeWhere((category) => category.id == id);
    _backend.notify();
  }
}

class FakeOrderRepository extends Fake implements OrderRepository {
  FakeOrderRepository(this._backend);

  final TestBackend _backend;

  @override
  Stream<List<OrderModel>> watchRecent({int limit = 200}) =>
      _backend.live(() => [..._backend.orders]);

  @override
  Future<void> markReadyToCollect(String orderId) async {
    _backend.calls.add('markReady:$orderId');
    _backend.replaceOrder(
      orderId,
      (order) => _copy(order, status: OrderStatus.outForDelivery),
    );
  }

  @override
  Future<void> markPacked(String orderId) async {
    _backend.throwIfTold();
    _backend.calls.add('markPacked:$orderId');
    _backend.replaceOrder(
      orderId,
      (order) => _copy(order, status: OrderStatus.packed),
    );
  }
}

class FakeUserRepository extends Fake implements UserRepository {
  FakeUserRepository(this._backend);

  final TestBackend _backend;

  @override
  Stream<List<UserModel>> watchAll() =>
      _backend.live(() => [..._backend.users]);
}

class FakePartnerRepository extends Fake implements DeliveryPartnerRepository {
  FakePartnerRepository(this._backend);

  final TestBackend _backend;

  @override
  Stream<List<DeliveryPartnerModel>> watchAll() =>
      _backend.live(() => [..._backend.partners]);

  @override
  Future<void> settleCash(String partnerId) async {
    _backend.throwIfTold();
    _backend.calls.add('settleCash:$partnerId');
  }
}

class FakeWithdrawalRepository extends Fake implements WithdrawalRepository {
  FakeWithdrawalRepository(this._backend);

  final TestBackend _backend;

  @override
  Stream<List<WithdrawalModel>> watchAll() =>
      _backend.live(() => [..._backend.withdrawals]);

  @override
  Future<void> settle(String id, {required bool paid}) async {
    _backend.calls.add('settleWithdrawal:$id:$paid');
    final index = _backend.withdrawals.indexWhere((w) => w.id == id);
    final old = _backend.withdrawals[index];
    _backend.withdrawals[index] = WithdrawalModel(
      id: old.id,
      partnerId: old.partnerId,
      amount: old.amount,
      status: paid ? WithdrawalStatus.paid : WithdrawalStatus.rejected,
      createdAt: old.createdAt,
    );
    _backend.notify();
  }
}

class FakeZoneRepository extends Fake implements ZoneRepository {
  FakeZoneRepository(this._backend);

  final TestBackend _backend;
  ZoneModel? lastSaved;

  @override
  Stream<List<ZoneModel>> watchAll() =>
      _backend.live(() => [..._backend.zones]);

  @override
  Future<void> save(ZoneModel zone) async {
    _backend.throwIfTold();
    _backend.calls.add('saveZone:${zone.id}:${zone.name}');
    lastSaved = zone;
    _backend.zones
      ..removeWhere((existing) => zone.id.isNotEmpty && existing.id == zone.id)
      ..add(
        zone.id.isNotEmpty
            ? zone
            : ZoneModel(
                id: 'zone-${_backend.zones.length + 1}',
                name: zone.name,
                storeId: zone.storeId,
                storeAddress: zone.storeAddress,
                centerLat: zone.centerLat,
                centerLng: zone.centerLng,
                radiusKm: zone.radiusKm,
                active: zone.active,
              ),
      );
    _backend.notify();
  }
}

class FakeCouponRepository extends Fake implements CouponRepository {
  FakeCouponRepository(this._backend);

  final TestBackend _backend;
  CouponModel? lastSaved;

  @override
  Stream<List<CouponModel>> watchAll() =>
      _backend.live(() => [..._backend.coupons]);

  @override
  Future<void> save(CouponModel coupon) async {
    _backend.throwIfTold();
    _backend.calls.add('saveCoupon:${coupon.code}');
    lastSaved = coupon;
    _backend.coupons
      ..removeWhere((c) => coupon.id.isNotEmpty && c.id == coupon.id)
      ..add(coupon);
    _backend.notify();
  }
}

class FakeSettingsRepository extends Fake implements SettingsRepository {
  FakeSettingsRepository(this._backend);

  final TestBackend _backend;

  @override
  Stream<CheckoutSettings> watchCheckout() =>
      _backend.live(() => _backend.checkout);

  @override
  Stream<({double basePay, double perKmPay})> watchPartnerPay() =>
      _backend.live(() => _backend.partnerPay);

  @override
  Stream<String?> watchSupportPhone() =>
      _backend.live(() => _backend.supportPhone);

  @override
  Future<void> saveCheckout(CheckoutSettings settings) async {
    _backend.throwIfTold();
    _backend.checkout = settings;
    _backend.calls.add('saveCheckout');
  }

  @override
  Future<void> savePartnerPay({
    required double basePay,
    required double perKmPay,
  }) async {
    _backend.partnerPay = (basePay: basePay, perKmPay: perKmPay);
    _backend.calls.add('savePartnerPay');
  }

  @override
  Future<void> saveSupportPhone(String phone) async {
    _backend.supportPhone = phone.trim().isEmpty ? null : phone.trim();
    _backend.calls.add('saveSupportPhone');
  }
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

/// The fake repositories a test may want to look inside.
late FakeZoneRepository zoneRepository;
late FakeCouponRepository couponRepository;

/// Runs the whole panel against [backend], in a browser-sized window unless
/// [size] says otherwise.
Future<void> pumpApp(
  WidgetTester tester,
  TestBackend backend, {
  Size size = const Size(1440, 1000),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  zoneRepository = FakeZoneRepository(backend);
  couponRepository = FakeCouponRepository(backend);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authServiceProvider.overrideWithValue(backend.auth),
        adminServiceProvider.overrideWithValue(FakeAdminService(backend)),
        productRepositoryProvider.overrideWithValue(
          FakeProductRepository(backend),
        ),
        categoryRepositoryProvider.overrideWithValue(
          FakeCategoryRepository(backend),
        ),
        orderRepositoryProvider.overrideWithValue(FakeOrderRepository(backend)),
        userRepositoryProvider.overrideWithValue(FakeUserRepository(backend)),
        partnerRepositoryProvider.overrideWithValue(
          FakePartnerRepository(backend),
        ),
        withdrawalRepositoryProvider.overrideWithValue(
          FakeWithdrawalRepository(backend),
        ),
        zoneRepositoryProvider.overrideWithValue(zoneRepository),
        couponRepositoryProvider.overrideWithValue(couponRepository),
        settingsRepositoryProvider.overrideWithValue(
          FakeSettingsRepository(backend),
        ),
        storageServiceProvider.overrideWithValue(FakeStorageService(backend)),
        documentPickerProvider.overrideWithValue(
          () async => backend.pickedDocument,
        ),
        clockProvider.overrideWithValue(() => testNow),
        launcherProvider.overrideWithValue((uri) async {
          backend.opened.add(uri);
          return true;
        }),
        zoneMapBuilderProvider.overrideWithValue(
          ({required zones, draft, required onTap}) => GestureDetector(
            onTap: () => onTap(const GeoPoint(26.9, 75.8)),
            child: Text(
              'map of ${zones.length} zones'
              '${draft == null ? '' : ', drawing ${draft.radiusKm} km'}',
            ),
          ),
        ),
      ],
      child: const AdminApp(),
    ),
  );
  await settle(tester);
}

/// Lets streams, futures, and short animations finish. `pumpAndSettle`
/// cannot be used: spinners never settle.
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

/// Opens a section from the side menu.
Future<void> openSection(WidgetTester tester, String label) =>
    tapVisible(tester, find.widgetWithText(ListTile, label));

/// A form field, found by its label.
Finder field(String label) => find.widgetWithText(TextFormField, label);
