import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../cart/cart_controller.dart';
import '../catalogue/catalogue_providers.dart';
import '../catalogue/price_cache.dart';
import '../providers.dart';

/// Fees and slot hours set by the admin; defaults until they load.
final checkoutSettingsProvider = StreamProvider<CheckoutSettings>(
  (ref) => ref.watch(settingsRepositoryProvider).watchCheckout(),
);

/// The store the shopper can collect from: the one behind the zone that
/// serves their delivery address. Null if it cannot be found.
final pickupZoneProvider = FutureProvider<ZoneModel?>((ref) async {
  final zoneId = ref.watch(sessionProvider).deliveryZoneId;
  if (zoneId == null) return null;
  return ref.watch(zoneRepositoryProvider).get(zoneId);
});

/// The coupons a shopper can use right now: switched on, in date, and not
/// used up.
final availableCouponsProvider = StreamProvider<List<CouponModel>>((ref) {
  final now = ref.watch(clockProvider);
  return ref
      .watch(couponRepositoryProvider)
      .watchAll()
      .map(
        (coupons) => [
          for (final coupon in coupons)
            if (coupon.isAvailableAt(now())) coupon,
        ],
      );
});

// ---- What the shopper has chosen at checkout ----

class CheckoutChoice {
  const CheckoutChoice({
    this.fulfilment = FulfilmentType.homeDelivery,
    this.slot,
    this.coupon,
  });

  final FulfilmentType fulfilment;

  /// Null means "as soon as possible" (Home Delivery only).
  final OrderSlot? slot;

  /// The coupon the shopper applied, if any. The server decides whether it
  /// really applies when the order is placed.
  final CouponModel? coupon;
}

final checkoutChoiceProvider =
    NotifierProvider<CheckoutChoiceController, CheckoutChoice>(
      CheckoutChoiceController.new,
    );

class CheckoutChoiceController extends Notifier<CheckoutChoice> {
  @override
  CheckoutChoice build() => const CheckoutChoice();

  void choose(FulfilmentType fulfilment, OrderSlot? slot) => state =
      CheckoutChoice(fulfilment: fulfilment, slot: slot, coupon: state.coupon);

  void applyCoupon(CouponModel? coupon) => state = CheckoutChoice(
    fulfilment: state.fulfilment,
    slot: state.slot,
    coupon: coupon,
  );

  void reset() => state = const CheckoutChoice();
}

// ---- The cart as the shopper sees it: products, prices, and a bill ----

class CartLine {
  const CartLine({
    required this.item,
    required this.product,
    required this.productLoaded,
    required this.price,
  });

  final CartItem item;
  final ProductModel? product;
  final bool productLoaded;

  /// The server-resolved unit price; null until it arrives.
  final ResolvedPrice? price;

  /// Why this line cannot be ordered as it stands, or null if it can.
  String? get problem {
    if (!productLoaded) return null;
    final product = this.product;
    if (product == null) return 'No longer available';
    if (product.stock <= 0) return 'Out of stock';
    if (product.stock < item.qty) return 'Only ${product.stock} left';
    final minQty = price?.minQty;
    if (minQty != null && item.qty < minQty) return 'Minimum order is $minQty';
    return null;
  }

  double? get total => price == null ? null : price!.finalPrice * item.qty;
}

class CartView {
  const CartView(this.lines);

  final List<CartLine> lines;

  bool get isEmpty => lines.isEmpty;

  /// Whether every line has loaded, is priced, and can be ordered.
  bool get canCheckout =>
      lines.isNotEmpty &&
      lines.every(
        (line) =>
            line.productLoaded && line.price != null && line.problem == null,
      );

  /// The sum of the priced lines. A display figure built from the resolved
  /// unit prices; the server works out the real total when the order is
  /// placed.
  double get itemTotal =>
      lines.fold(0, (total, line) => total + (line.total ?? 0));
}

final cartViewProvider = Provider<CartView>((ref) {
  final cart = ref.watch(cartProvider);
  final prices = ref.watch(pricesProvider);
  return CartView([
    for (final item in cart.items)
      () {
        final product = ref.watch(productProvider(item.productId));
        return CartLine(
          item: item,
          product: product.value,
          productLoaded: product.hasValue,
          price: prices[item.productId],
        );
      }(),
  ]);
});

/// The bill the shopper is shown before ordering.
class BillPreview {
  const BillPreview({
    required this.itemTotal,
    required this.discount,
    required this.deliveryFee,
    required this.handlingFee,
  });

  final double itemTotal;

  /// What the applied coupon would take off; the server confirms it.
  final double discount;
  final double deliveryFee;
  final double handlingFee;

  double get toPay => itemTotal - discount + deliveryFee + handlingFee;
}

final billPreviewProvider = Provider<BillPreview>((ref) {
  final settings =
      ref.watch(checkoutSettingsProvider).value ?? const CheckoutSettings();
  final choice = ref.watch(checkoutChoiceProvider);
  final itemTotal = ref.watch(cartViewProvider).itemTotal;
  return BillPreview(
    itemTotal: itemTotal,
    discount: choice.coupon?.previewDiscount(itemTotal) ?? 0,
    deliveryFee: choice.fulfilment == FulfilmentType.homeDelivery
        ? settings.deliveryFee
        : 0,
    handlingFee: settings.handlingFee,
  );
});

// ---- Placing the order ----

sealed class PlacementResult {
  const PlacementResult();
}

/// The server accepted the order and priced it.
class OrderConfirmed extends PlacementResult {
  const OrderConfirmed(this.order);

  final OrderModel order;
}

/// The server turned the order down; [message] says why.
class OrderRejected extends PlacementResult {
  const OrderRejected(this.message);

  final String message;
}

/// The order was sent but the server has not answered yet.
class OrderPending extends PlacementResult {
  const OrderPending(this.orderId);

  final String orderId;
}

final orderPlacerProvider = Provider<OrderPlacer>(OrderPlacer.new);

class OrderPlacer {
  OrderPlacer(this._ref);

  final Ref _ref;

  /// How long to wait for the server to confirm before giving up watching.
  static const _confirmationTimeout = Duration(seconds: 40);

  /// Sends the cart as an order and waits for the server's verdict. Only
  /// product ids, quantities, and the shopper's choices are sent; the server
  /// prices the order and empties the cart when it confirms.
  Future<PlacementResult> place() async {
    final session = _ref.read(sessionProvider);
    final user = session.user;
    final cart = _ref.read(cartProvider);
    final choice = _ref.read(checkoutChoiceProvider);
    if (user == null || cart.isEmpty) {
      return const OrderRejected('Your cart is empty.');
    }
    final homeDelivery = choice.fulfilment == FulfilmentType.homeDelivery;
    final orders = _ref.read(orderRepositoryProvider);

    final orderId = await orders.place(
      userId: user.uid,
      items: cart.items,
      fulfilmentType: choice.fulfilment,
      address: homeDelivery ? session.deliveryAddress : null,
      pickupZoneId: homeDelivery ? null : session.deliveryZoneId,
      slot: choice.slot,
      couponCode: choice.coupon?.code,
    );

    try {
      final order = await orders
          .watch(orderId)
          .where((order) => order != null && order.status != OrderStatus.placed)
          .first
          .timeout(_confirmationTimeout);
      if (order!.status == OrderStatus.cancelled) {
        return OrderRejected(
          order.cancelMessage ?? 'We could not place this order.',
        );
      }
      _ref.read(checkoutChoiceProvider.notifier).reset();
      return OrderConfirmed(order);
    } on TimeoutException {
      debugPrint('Order $orderId not confirmed in time');
      return OrderPending(orderId);
    }
  }
}
