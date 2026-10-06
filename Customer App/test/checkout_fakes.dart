import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:theMart_shared/the_mart_shared.dart';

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

class FakeSettingsRepository extends Fake implements SettingsRepository {
  CheckoutSettings settings = const CheckoutSettings(deliveryFee: 20);

  @override
  Stream<CheckoutSettings> watchCheckout() => Stream.value(settings);
}

class FakeZoneRepository extends Fake implements ZoneRepository {
  ZoneModel? zone = pickupZone;

  @override
  Future<ZoneModel?> get(String id) async => zone?.id == id ? zone : null;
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
  });

  final String userId;
  final List<CartItem> items;
  final FulfilmentType fulfilmentType;
  final AddressModel? address;
  final String? pickupZoneId;
  final OrderSlot? slot;
}

/// Orders in memory, with a stand-in for the `onOrderCreate` Cloud
/// Function: shortly after an order is placed it is priced and confirmed
/// (and the cart emptied), or cancelled with [rejectWith].
class FakeOrderRepository extends Fake implements OrderRepository {
  FakeOrderRepository({
    required this.prices,
    required this.carts,
    required this.settings,
  });

  final FakePriceResolverService prices;
  final FakeCartRepository carts;
  final FakeSettingsRepository settings;

  final List<PlacedOrder> placed = [];
  final Map<String, OrderModel> orders = {};
  final _changes = StreamController<String>.broadcast();

  /// When set, the server cancels the order with this message.
  String? rejectWith;

  /// When true, the server never answers.
  bool neverAnswers = false;

  /// When set, sending the order fails with it.
  Object? placeError;

  @override
  Future<String> place({
    required String userId,
    required List<CartItem> items,
    required FulfilmentType fulfilmentType,
    AddressModel? address,
    String? pickupZoneId,
    OrderSlot? slot,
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
    );
    placed.add(request);
    final id = 'order-abc12${placed.length}';
    orders[id] = OrderModel(
      id: id,
      userId: userId,
      accountTypeAtOrder: AccountType.customer,
      fulfilmentType: fulfilmentType,
      address: address,
      pickupZoneId: pickupZoneId,
      slot: slot,
      totals: const OrderTotals(itemTotal: 0, grandTotal: 0),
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
    final homeDelivery = request.fulfilmentType == FulfilmentType.homeDelivery;
    if (rejection != null) {
      orders[id] = OrderModel(
        id: id,
        userId: request.userId,
        accountTypeAtOrder: AccountType.customer,
        status: OrderStatus.cancelled,
        cancelReason: 'out-of-stock',
        cancelMessage: rejection,
        totals: const OrderTotals(itemTotal: 0, grandTotal: 0),
      );
    } else {
      final items = [
        for (final item in request.items)
          OrderItem(
            productId: item.productId,
            name: item.productId,
            qty: item.qty,
            mrp: prices.prices[item.productId]!.mrp,
            unitPrice: prices.prices[item.productId]!.finalPrice,
          ),
      ];
      final itemTotal = items.fold<double>(
        0,
        (total, item) => total + item.unitPrice * item.qty,
      );
      final deliveryFee = homeDelivery ? settings.settings.deliveryFee : 0.0;
      final handlingFee = settings.settings.handlingFee;
      orders[id] = OrderModel(
        id: id,
        userId: request.userId,
        accountTypeAtOrder: AccountType.customer,
        items: items,
        status: OrderStatus.confirmed,
        fulfilmentType: request.fulfilmentType,
        address: request.address,
        pickupZoneId: request.pickupZoneId,
        slot: request.slot,
        paymentMethod: PaymentMethod.cod,
        totals: OrderTotals(
          itemTotal: itemTotal,
          deliveryFee: deliveryFee,
          handlingFee: handlingFee,
          grandTotal: itemTotal + deliveryFee + handlingFee,
        ),
      );
      carts.replace(request.userId, CartModel(userId: request.userId));
    }
    _changes.add(id);
  }

  // Built on a controller whose cancel completes at once. With `async*`, or
  // by returning the inner subscription's cancel future, cancellation only
  // finishes on the real event loop, which a widget test's fake clock never
  // runs; anything awaiting `watch(id).first` would then hang.
  @override
  Stream<OrderModel?> watch(String id) {
    late final StreamController<OrderModel?> controller;
    StreamSubscription<String>? changes;
    controller = StreamController<OrderModel?>(
      onListen: () {
        controller.add(orders[id]);
        changes = _changes.stream
            .where((changed) => changed == id)
            .listen((_) => controller.add(orders[id]));
      },
      onCancel: () {
        changes?.cancel();
      },
    );
    return controller.stream;
  }
}
