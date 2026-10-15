import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import 'catalogue_fakes.dart';

/// The moment the tests run at: a Wednesday afternoon, 3:10 PM.
final testNow = DateTime(2026, 10, 7, 15, 10);

const pickupZone = ZoneModel(
  id: 'mahesh-nagar',
  name: 'Mahesh Nagar Zone',
  storeId: 'store-mahesh-nagar',
  storeAddress: '92, 80 Feet Rd, Mahesh Nagar, Jaipur',
  centerLat: 26.8801016,
  centerLng: 75.785066,
  radiusKm: 5,
);

/// Two usable coupons, one that has expired, and one switched off.
final testCoupons = <CouponModel>[
  const CouponModel(
    id: 'welcome50',
    code: 'WELCOME50',
    description: '₹50 off orders above ₹300',
    type: DiscountType.fixed,
    value: 50,
    minOrderValue: 300,
  ),
  const CouponModel(
    id: 'save10',
    code: 'SAVE10',
    description: '10% off your order',
    type: DiscountType.percent,
    value: 10,
  ),
  CouponModel(
    id: 'old',
    code: 'DIWALI25',
    description: 'Last year\'s offer',
    type: DiscountType.fixed,
    value: 25,
    validTo: DateTime(2025, 11, 1),
  ),
  const CouponModel(
    id: 'off',
    code: 'STAFF',
    type: DiscountType.percent,
    value: 50,
    active: false,
  ),
];

class FakeCouponRepository extends Fake implements CouponRepository {
  List<CouponModel> coupons = testCoupons;

  @override
  Stream<List<CouponModel>> watchAll() => Stream.value(coupons);
}

class FakeSettingsRepository extends Fake implements SettingsRepository {
  CheckoutSettings settings = const CheckoutSettings(deliveryFee: 20);
  List<String> trending = const ['Atta', 'Rice'];

  @override
  Stream<List<String>> watchTrendingSearches() => Stream.value(trending);

  String? supportPhone;

  @override
  Stream<String?> watchSupportPhone() => Stream.value(supportPhone);

  @override
  Stream<CheckoutSettings> watchCheckout() => Stream.value(settings);
}

class FakeZoneRepository extends Fake implements ZoneRepository {
  ZoneModel? zone = pickupZone;

  @override
  Future<ZoneModel?> get(String id) async => zone?.id == id ? zone : null;
}

class FakeDeliveryRepository extends Fake implements DeliveryRepository {
  final Map<String, DeliveryModel> deliveries = {};

  @override
  Stream<DeliveryModel?> watch(String id) => Stream.value(deliveries[id]);
}

/// What a buyer app sent when it placed an order.
class PlacedOrder {
  const PlacedOrder({
    required this.userId,
    required this.items,
    required this.fulfilmentType,
    required this.address,
    required this.pickupZoneId,
    required this.slot,
    required this.couponCode,
  });

  final String userId;
  final List<CartItem> items;
  final FulfilmentType fulfilmentType;
  final AddressModel? address;
  final String? pickupZoneId;
  final OrderSlot? slot;
  final String? couponCode;
}

/// Orders in memory, with a stand-in for the `onOrderCreate` Cloud
/// Function: shortly after an order is placed it is priced and confirmed
/// (and the cart emptied), or cancelled with [rejectWith].
class FakeOrderRepository extends Fake implements OrderRepository {
  FakeOrderRepository({
    required this.prices,
    required this.carts,
    required this.settings,
    required this.coupons,
  });

  final FakePriceResolverService prices;
  final FakeCartRepository carts;
  final FakeSettingsRepository settings;
  final FakeCouponRepository coupons;

  final List<PlacedOrder> placed = [];
  final Map<String, OrderModel> orders = {};
  final List<({String orderId, int stars, String comment})> ratings = [];
  final _changes = StreamController<String>.broadcast();

  /// When set, the server cancels the order with this message.
  String? rejectWith;

  /// When true, the server never answers.
  bool neverAnswers = false;

  /// When set, sending the order fails with it.
  Object? placeError;

  /// When set, saving a rating fails with it.
  Object? rateError;

  /// Adds or replaces an order, as the server or an admin would.
  void put(OrderModel order) {
    orders[order.id] = order;
    _changes.add(order.id);
  }

  /// Changes fields of an existing order, as the server or an admin would.
  void update(String id, Map<String, dynamic> fields) =>
      put(OrderModel.fromMap(id, {...orders[id]!.toMap(), ...fields}));

  /// A stream that emits [read] now and again after every change.
  ///
  /// Built on a controller whose cancel completes at once. With `async*`, or
  /// by returning the inner subscription's cancel future, cancellation only
  /// finishes on the real event loop, which a widget test's fake clock never
  /// runs; anything awaiting `.first` on the stream would then hang.
  Stream<T> _live<T>(T Function() read) {
    late final StreamController<T> controller;
    StreamSubscription<String>? changes;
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

  @override
  Stream<OrderModel?> watch(String id) => _live(() => orders[id]);

  @override
  Stream<List<OrderModel>> watchForUser(String userId) => _live(
    () => [
      for (final order in orders.values.toList().reversed)
        if (order.userId == userId) order,
    ],
  );

  @override
  Stream<String?> watchHandoverCode(String orderId) => _live(() {
    final order = orders[orderId];
    return order == null || order.status == OrderStatus.placed ? null : '4821';
  });

  @override
  Future<void> rate(
    String orderId, {
    required int stars,
    String comment = '',
  }) async {
    final error = rateError;
    if (error != null) throw error;
    ratings.add((orderId: orderId, stars: stars, comment: comment));
    update(orderId, {
      'rating': {'stars': stars, 'comment': comment, 'ratedAt': null},
    });
  }

  @override
  Future<String> place({
    required String userId,
    required List<CartItem> items,
    required FulfilmentType fulfilmentType,
    AddressModel? address,
    String? pickupZoneId,
    OrderSlot? slot,
    String? couponCode,
  }) async {
    final error = placeError;
    if (error != null) throw error;
    final request = PlacedOrder(
      userId: userId,
      items: items,
      fulfilmentType: fulfilmentType,
      address: address,
      pickupZoneId: pickupZoneId,
      slot: slot,
      couponCode: couponCode,
    );
    placed.add(request);
    final id = 'order-abc12${placed.length}';
    put(
      OrderModel(
        id: id,
        userId: userId,
        accountTypeAtOrder: AccountType.customer,
        fulfilmentType: fulfilmentType,
        address: address,
        pickupZoneId: pickupZoneId,
        slot: slot,
        totals: const OrderTotals(itemTotal: 0, grandTotal: 0),
        createdAt: testNow,
      ),
    );
    if (!neverAnswers) {
      Future<void>.delayed(
        const Duration(milliseconds: 50),
        () => _answer(id, request),
      );
    }
    return id;
  }

  void _answer(String id, PlacedOrder request) {
    final rejection = rejectWith;
    if (rejection != null) {
      update(id, {
        'status': OrderStatus.cancelled.name,
        'cancelReason': 'out-of-stock',
        'cancelMessage': rejection,
      });
      return;
    }
    carts.replace(request.userId, CartModel(userId: request.userId));
    put(
      confirmedOrder(
        id: id,
        userId: request.userId,
        items: request.items,
        fulfilmentType: request.fulfilmentType,
        address: request.address,
        pickupZoneId: request.pickupZoneId,
        slot: request.slot,
        couponCode: request.couponCode,
      ),
    );
  }

  /// An order as the server would confirm it: priced from the resolver's
  /// prices, with the checkout fees applied.
  OrderModel confirmedOrder({
    required String id,
    required String userId,
    required List<CartItem> items,
    FulfilmentType fulfilmentType = FulfilmentType.homeDelivery,
    AddressModel? address,
    String? pickupZoneId,
    OrderSlot? slot,
    String? couponCode,
    OrderStatus status = OrderStatus.confirmed,
    String? deliveryId,
  }) {
    final homeDelivery = fulfilmentType == FulfilmentType.homeDelivery;
    final lines = [
      for (final item in items)
        OrderItem(
          productId: item.productId,
          name: productNames[item.productId] ?? item.productId,
          qty: item.qty,
          mrp: prices.prices[item.productId]!.mrp,
          unitPrice: prices.prices[item.productId]!.finalPrice,
        ),
    ];
    final itemTotal = lines.fold<double>(
      0,
      (total, line) => total + line.unitPrice * line.qty,
    );
    final deliveryFee = homeDelivery ? settings.settings.deliveryFee : 0.0;
    final handlingFee = settings.settings.handlingFee;
    final coupon = coupons.coupons
        .where((candidate) => candidate.code == couponCode)
        .firstOrNull;
    final discount = coupon?.previewDiscount(itemTotal) ?? 0.0;
    return OrderModel(
      id: id,
      userId: userId,
      accountTypeAtOrder: AccountType.customer,
      items: lines,
      status: status,
      fulfilmentType: fulfilmentType,
      address: address,
      pickupZoneId: pickupZoneId,
      slot: slot,
      paymentMethod: PaymentMethod.cod,
      couponCode: coupon?.code,
      deliveryId: deliveryId,
      totals: OrderTotals(
        itemTotal: itemTotal,
        deliveryFee: deliveryFee,
        handlingFee: handlingFee,
        discount: discount,
        grandTotal: itemTotal - discount + deliveryFee + handlingFee,
      ),
      createdAt: testNow,
    );
  }
}
