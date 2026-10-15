import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import 'fakes.dart';

/// A signed-in shopper with a serviceable address and things in the cart:
/// 2 × atta at ₹212.50 and 1 × maida at ₹52, so ₹477 of items.
TestBackend _shopperWithCart([
  List<CartItem> items = const [
    CartItem(productId: 'atta-5kg', qty: 2),
    CartItem(productId: 'maida-1kg', qty: 1),
  ],
]) {
  final backend = TestBackend.withCustomer(addresses: [savedAddress()]);
  backend.carts.carts['uid-1'] = CartModel(userId: 'uid-1', items: items);
  return backend;
}

Finder _navTab(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

Future<void> _openCart(WidgetTester tester) =>
    tapVisible(tester, _navTab('Cart'));

Future<void> _openFulfilment(WidgetTester tester) async {
  await _openCart(tester);
  await tapVisible(tester, find.text('Proceed to Checkout'));
}

Future<void> _openCheckout(WidgetTester tester) async {
  await _openFulfilment(tester);
  await tapVisible(tester, find.text('Continue to Checkout'));
}

void main() {
  group('Cart', () {
    testWidgets('lists the items with line totals and the bill', (
      tester,
    ) async {
      await pumpApp(tester, _shopperWithCart());
      await _openCart(tester);

      expect(find.text('Cart (3 items)'), findsOneWidget);
      expect(find.text('Whole Wheat Atta'), findsOneWidget);
      expect(find.text('Maida'), findsOneWidget);
      expect(find.text('₹425'), findsOneWidget); // 2 × ₹212.50
      expect(find.text('₹52'), findsOneWidget);
      expect(find.text('₹477'), findsOneWidget); // item total
      expect(find.text('₹20'), findsOneWidget); // delivery fee
      expect(find.text('₹497'), findsOneWidget); // to pay
    });

    testWidgets('changing a quantity updates the saved cart and the bill', (
      tester,
    ) async {
      final backend = _shopperWithCart();
      await pumpApp(tester, backend);
      await _openCart(tester);

      await tapVisible(tester, find.byTooltip('Increase quantity').first);

      expect(backend.carts.carts['uid-1']!.quantityOf('atta-5kg'), 3);
      expect(find.text('Cart (4 items)'), findsOneWidget);
      expect(find.text('₹709.50'), findsOneWidget); // 637.50 + 52 + 20
    });

    testWidgets('removing the last unit of every item empties the cart', (
      tester,
    ) async {
      final backend = _shopperWithCart(const [
        CartItem(productId: 'maida-1kg', qty: 1),
      ]);
      await pumpApp(tester, backend);
      await _openCart(tester);

      await tapVisible(tester, find.byTooltip('Remove from cart'));

      expect(find.text('Your cart is empty.'), findsOneWidget);
      expect(backend.carts.carts['uid-1']!.isEmpty, isTrue);

      await tapVisible(tester, find.text('Start shopping'));
      expect(find.text('Shop by Category'), findsOneWidget);
    });

    testWidgets('an out-of-stock item blocks checkout until it is removed', (
      tester,
    ) async {
      final backend = _shopperWithCart(const [
        CartItem(productId: 'maida-1kg', qty: 1),
        CartItem(productId: 'soap-4', qty: 1),
      ]);
      await pumpApp(tester, backend);
      await _openCart(tester);

      expect(find.text('Out of stock'), findsOneWidget);
      await tapVisible(tester, find.text('Proceed to Checkout'));
      expect(find.text('How do you want it?'), findsNothing);

      await tapVisible(tester, find.byTooltip('Remove from cart').last);
      await tapVisible(tester, find.text('Proceed to Checkout'));
      expect(find.text('How do you want it?'), findsOneWidget);
    });

    testWidgets('asking for more than is in stock blocks checkout', (
      tester,
    ) async {
      final backend = _shopperWithCart(const [
        CartItem(productId: 'maida-1kg', qty: 60),
      ]);
      await pumpApp(tester, backend);
      await _openCart(tester);

      expect(find.text('Only 50 left'), findsOneWidget);
      await tapVisible(tester, find.text('Proceed to Checkout'));
      expect(find.text('How do you want it?'), findsNothing);
    });
  });

  group('Choose fulfilment', () {
    testWidgets('offers Home Delivery and Pickup Point with time slots', (
      tester,
    ) async {
      await pumpApp(tester, _shopperWithCart());
      await _openFulfilment(tester);

      expect(find.text('HOME DELIVERY'), findsOneWidget);
      expect(find.textContaining('₹20 delivery fee'), findsOneWidget);
      expect(find.text('PICKUP POINT'), findsOneWidget);
      expect(
        find.textContaining('92, 80 Feet Rd, Mahesh Nagar, Jaipur'),
        findsOneWidget,
      );
      expect(find.text('As soon as possible'), findsOneWidget);
      expect(find.text('Today, 4–6 PM'), findsOneWidget);
      expect(find.text('Tomorrow, 8–10 AM'), findsOneWidget);
    });

    testWidgets('Home Delivery as soon as possible is the default', (
      tester,
    ) async {
      await pumpApp(tester, _shopperWithCart());
      await _openCheckout(tester);

      expect(find.text('Home Delivery • As soon as possible'), findsOneWidget);
      expect(find.text('Place Order · ₹497'), findsOneWidget);
    });

    testWidgets('Pickup Point is free and needs a slot, so the first is '
        'chosen', (tester) async {
      await pumpApp(tester, _shopperWithCart());
      await _openFulfilment(tester);

      await tapVisible(tester, find.text('PICKUP POINT'));
      expect(find.text('As soon as possible'), findsNothing);
      await tapVisible(tester, find.text('Continue to Checkout'));

      expect(find.text('Pickup Point • Today, 4–6 PM'), findsOneWidget);
      expect(find.text('Mahesh Nagar Zone'), findsOneWidget);
      expect(find.text('Delivery fee'), findsNothing);
      expect(find.text('Place Order · ₹477'), findsOneWidget);
    });

    testWidgets('Pickup Point cannot be chosen when no store is known', (
      tester,
    ) async {
      final backend = _shopperWithCart()..zones.zone = null;
      await pumpApp(tester, backend);
      await _openFulfilment(tester);

      expect(find.textContaining('Pickup is not available'), findsOneWidget);
      await tapVisible(tester, find.text('PICKUP POINT'));
      await tapVisible(tester, find.text('Continue to Checkout'));

      expect(find.textContaining('Home Delivery •'), findsOneWidget);
    });

    testWidgets('shows the admin\'s checkout banner when one is set', (
      tester,
    ) async {
      final backend = _shopperWithCart()
        ..settings.settings = const CheckoutSettings(
          deliveryFee: 20,
          banner: 'Minimum 7% off MRP, every day',
        );
      await pumpApp(tester, backend);
      await _openFulfilment(tester);

      // The banner sits under the slots, below the fold in the test font.
      await tester.scrollUntilVisible(
        find.text('Minimum 7% off MRP, every day'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Minimum 7% off MRP, every day'), findsOneWidget);
    });
  });

  group('Checkout', () {
    testWidgets('shows the address, Cash on Delivery only, and the bill', (
      tester,
    ) async {
      await pumpApp(tester, _shopperWithCart());
      await _openCheckout(tester);

      expect(find.text('Delivery Address'), findsOneWidget);
      expect(
        find.text('12 Shanti Path, Mahesh Nagar, Jaipur, 302015'),
        findsOneWidget,
      );
      expect(find.text('Cash on Delivery'), findsOneWidget);
      for (final other in ['UPI', 'Card', 'Net Banking', 'Wallet']) {
        expect(find.textContaining(other), findsNothing);
      }
      expect(find.text('₹477'), findsOneWidget);
      expect(find.text('₹497'), findsOneWidget);
    });

    testWidgets('places the order with ids and quantities only, then shows '
        'the server\'s confirmation', (tester) async {
      final backend = _shopperWithCart();
      await pumpApp(tester, backend);
      await _openCheckout(tester);

      await tapVisible(tester, find.text('Place Order · ₹497'));

      final sent = backend.orders.placed.single;
      expect(sent.userId, 'uid-1');
      expect(sent.fulfilmentType, FulfilmentType.homeDelivery);
      expect(sent.address!.line1, '12 Shanti Path');
      expect(sent.pickupZoneId, isNull);
      expect(sent.slot, isNull);
      expect(
        [for (final item in sent.items) item.toMap()],
        [
          {'productId': 'atta-5kg', 'qty': 2},
          {'productId': 'maida-1kg', 'qty': 1},
        ],
      );

      expect(find.text('Order confirmed'), findsOneWidget);
      expect(find.text('Order #ABC121 • 3 items'), findsOneWidget);
      expect(find.text('Arriving in 10–30 minutes'), findsOneWidget);
      expect(find.text('Keep ₹497 ready to pay in cash'), findsOneWidget);
      expect(find.text('₹497'), findsOneWidget);
    });

    testWidgets('the cart is empty after a confirmed order', (tester) async {
      final backend = _shopperWithCart();
      await pumpApp(tester, backend);
      await _openCheckout(tester);
      await tapVisible(tester, find.text('Place Order · ₹497'));

      await tapVisible(tester, find.text('Continue shopping'));
      expect(find.text('Shop by Category'), findsOneWidget);

      await _openCart(tester);
      expect(find.text('Your cart is empty.'), findsOneWidget);
    });

    testWidgets('a chosen slot is sent with the order and shown afterwards', (
      tester,
    ) async {
      final backend = _shopperWithCart();
      await pumpApp(tester, backend);
      await _openFulfilment(tester);

      await tapVisible(tester, find.text('Today, 6–8 PM'));
      await tapVisible(tester, find.text('Continue to Checkout'));
      expect(find.text('Home Delivery • Today, 6–8 PM'), findsOneWidget);
      await tapVisible(tester, find.text('Place Order · ₹497'));

      final slot = backend.orders.placed.single.slot!;
      expect(slot.start, DateTime(2026, 10, 7, 18));
      expect(slot.end, DateTime(2026, 10, 7, 20));
      expect(find.text('Today, 6–8 PM'), findsOneWidget);
    });

    testWidgets('a pickup order names the store and carries no address', (
      tester,
    ) async {
      final backend = _shopperWithCart();
      await pumpApp(tester, backend);
      await _openFulfilment(tester);
      await tapVisible(tester, find.text('PICKUP POINT'));
      await tapVisible(tester, find.text('Continue to Checkout'));

      await tapVisible(tester, find.text('Place Order · ₹477'));

      final sent = backend.orders.placed.single;
      expect(sent.fulfilmentType, FulfilmentType.pickupPoint);
      expect(sent.pickupZoneId, 'mahesh-nagar');
      expect(sent.address, isNull);
      expect(sent.slot!.start, DateTime(2026, 10, 7, 16));
      expect(find.text('Order confirmed'), findsOneWidget);
      expect(find.text('Pickup Point'), findsOneWidget);
      expect(find.text('Keep ₹477 ready to pay in cash'), findsOneWidget);
    });

    testWidgets('a rejected order says why and keeps the cart', (tester) async {
      final backend = _shopperWithCart()
        ..orders.rejectWith = 'Whole Wheat Atta is out of stock.';
      await pumpApp(tester, backend);
      await _openCheckout(tester);

      await tapVisible(tester, find.text('Place Order · ₹497'));

      expect(find.text('Whole Wheat Atta is out of stock.'), findsOneWidget);
      expect(find.text('Order confirmed'), findsNothing);
      expect(find.text('Checkout'), findsOneWidget);
      expect(backend.carts.carts['uid-1']!.totalQuantity, 3);
    });

    testWidgets('says so when the order could not be sent', (tester) async {
      final backend = _shopperWithCart()
        ..orders.placeError = Exception('offline');
      await pumpApp(tester, backend);
      await _openCheckout(tester);

      await tapVisible(tester, find.text('Place Order · ₹497'));

      expect(
        find.textContaining('We could not place your order'),
        findsOneWidget,
      );
      expect(backend.orders.placed, isEmpty);
      expect(backend.carts.carts['uid-1']!.totalQuantity, 3);
    });

    testWidgets('if the server is slow, the shopper is sent to Orders rather '
        'than left waiting', (tester) async {
      final backend = _shopperWithCart()..orders.neverAnswers = true;
      await pumpApp(tester, backend);
      await _openCheckout(tester);

      await tester.ensureVisible(find.text('Place Order · ₹497'));
      await tester.tap(find.text('Place Order · ₹497'));
      await tester.pump(const Duration(seconds: 41));
      await settle(tester);

      expect(backend.orders.placed, hasLength(1));
      expect(find.textContaining('taking longer than usual'), findsOneWidget);
      expect(find.text('Order #ABC121'), findsOneWidget);
      expect(find.text('Placing order'), findsOneWidget);
    });

    testWidgets('"Change" goes to pick another delivery address', (
      tester,
    ) async {
      await pumpApp(tester, _shopperWithCart());
      await _openCheckout(tester);

      await tapVisible(tester, find.text('Change'));

      expect(find.text('Set your location'), findsOneWidget);
    });
  });
}
