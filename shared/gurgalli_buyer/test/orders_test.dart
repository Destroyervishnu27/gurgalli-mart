import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import 'fakes.dart';

const _items = [
  CartItem(productId: 'atta-5kg', qty: 2),
  CartItem(productId: 'maida-1kg', qty: 1),
];

/// A signed-in shopper who already has one order, in the given state.
TestBackend _shopperWithOrder({
  OrderStatus status = OrderStatus.confirmed,
  FulfilmentType fulfilmentType = FulfilmentType.homeDelivery,
  String? deliveryId,
}) {
  final backend = TestBackend.withCustomer(addresses: [savedAddress()]);
  final homeDelivery = fulfilmentType == FulfilmentType.homeDelivery;
  backend.orders.put(
    backend.orders.confirmedOrder(
      id: 'order-xyz789',
      userId: 'uid-1',
      items: _items,
      fulfilmentType: fulfilmentType,
      address: homeDelivery ? savedAddress() : null,
      pickupZoneId: homeDelivery ? null : 'mahesh-nagar',
      slot: homeDelivery
          ? null
          : OrderSlot(
              start: DateTime(2026, 10, 7, 16),
              end: DateTime(2026, 10, 7, 18),
            ),
      status: status,
      deliveryId: deliveryId,
    ),
  );
  return backend;
}

Finder _navTab(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

Future<void> _openOrder(WidgetTester tester) async {
  await tapVisible(tester, _navTab('Orders'));
  await tapVisible(tester, find.text('Order #XYZ789'));
}

/// The label of the step the order has reached (shown in bold).
String _currentStep(WidgetTester tester, List<String> labels) => labels
    .where(
      (label) =>
          // The status chip can repeat a step's name; the step is last.
          tester.widget<Text>(find.text(label).last).style?.fontWeight ==
          FontWeight.w700,
    )
    .single;

void main() {
  group('Orders', () {
    testWidgets('is empty before the first order', (tester) async {
      await pumpApp(
        tester,
        TestBackend.withCustomer(addresses: [savedAddress()]),
      );
      await tapVisible(tester, _navTab('Orders'));

      expect(find.text('Your orders will appear here.'), findsOneWidget);
    });

    testWidgets('lists an order with its reference, contents, total, and '
        'status', (tester) async {
      await pumpApp(tester, _shopperWithOrder());
      await tapVisible(tester, _navTab('Orders'));

      expect(find.text('Order #XYZ789'), findsOneWidget);
      expect(find.text('7 Oct, 3:10 PM'), findsOneWidget);
      expect(find.text('Whole Wheat Atta, Maida'), findsOneWidget);
      expect(find.text('3 items • ₹497'), findsOneWidget);
      expect(find.text('Confirmed'), findsOneWidget);
    });

    testWidgets('shows only the signed-in shopper\'s orders', (tester) async {
      final backend = _shopperWithOrder();
      backend.orders.put(
        backend.orders.confirmedOrder(
          id: 'order-other1',
          userId: 'someone-else',
          items: _items,
        ),
      );
      await pumpApp(tester, backend);
      await tapVisible(tester, _navTab('Orders'));

      expect(find.text('Order #XYZ789'), findsOneWidget);
      expect(find.text('Order #OTHER1'), findsNothing);
    });

    testWidgets('a newly placed order appears, and can be tracked from the '
        'confirmation', (tester) async {
      final backend = TestBackend.withCustomer(addresses: [savedAddress()]);
      backend.carts.carts['uid-1'] = const CartModel(
        userId: 'uid-1',
        items: _items,
      );
      await pumpApp(tester, backend);
      await tapVisible(tester, _navTab('Cart'));
      await tapVisible(tester, find.text('Proceed to Checkout'));
      await tapVisible(tester, find.text('Continue to Checkout'));
      await tapVisible(tester, find.text('Place Order · ₹497'));

      await tapVisible(tester, find.text('Track order'));

      expect(find.text('Order #ABC121'), findsOneWidget);
      expect(find.text('Arriving in 10–30 minutes'), findsOneWidget);
    });
  });

  group('Order tracking', () {
    const steps = ['Placed', 'Packed', 'Out', 'Delivered'];

    testWidgets('shows progress, the handover code, the items, and the bill', (
      tester,
    ) async {
      await pumpApp(tester, _shopperWithOrder());
      await _openOrder(tester);

      expect(find.text('tracking map'), findsOneWidget);
      expect(find.text('Arriving in 10–30 minutes'), findsOneWidget);
      expect(_currentStep(tester, steps), 'Placed');
      expect(
        find.text('Give this code to the delivery partner'),
        findsOneWidget,
      );
      expect(find.text('4821'), findsOneWidget);
      expect(find.text('2 × Whole Wheat Atta'), findsOneWidget);
      expect(find.text('₹425'), findsOneWidget);
      expect(find.text('₹497'), findsOneWidget);
      expect(find.text('Total (Cash on Delivery)'), findsOneWidget);
    });

    testWidgets('follows the order live as its status changes', (tester) async {
      final backend = _shopperWithOrder();
      await pumpApp(tester, backend);
      await _openOrder(tester);

      backend.orders.update('order-xyz789', {'status': 'packed'});
      await settle(tester);
      expect(_currentStep(tester, steps), 'Packed');

      backend.orders.update('order-xyz789', {'status': 'outForDelivery'});
      await settle(tester);
      expect(_currentStep(tester, steps), 'Out');
      expect(find.text('On the way'), findsOneWidget);

      backend.orders.update('order-xyz789', {'status': 'delivered'});
      await settle(tester);
      expect(_currentStep(tester, steps), 'Delivered');
      expect(find.text('Rate this order'), findsOneWidget);
      // Once delivered there is nothing left to track or hand over.
      expect(find.text('tracking map'), findsNothing);
      expect(find.text('4821'), findsNothing);
    });

    testWidgets('shows the delivery partner, their position, and calls them', (
      tester,
    ) async {
      final backend = _shopperWithOrder(
        status: OrderStatus.outForDelivery,
        deliveryId: 'd1',
      );
      backend.deliveries.deliveries['d1'] = const DeliveryModel(
        id: 'd1',
        orderId: 'order-xyz789',
        partnerId: 'partner-1',
        userId: 'uid-1',
        partnerName: 'Ravi Kumar',
        partnerPhone: '+919812345678',
        status: DeliveryStatus.pickedUp,
        currentLocation: GeoPoint(26.87, 75.79),
      );
      await pumpApp(tester, backend);
      await _openOrder(tester);

      expect(find.text('Ravi Kumar'), findsOneWidget);
      expect(find.text('tracking map, partner@26.87,75.79'), findsOneWidget);

      await tapVisible(tester, find.text('CALL'));
      expect(backend.dialled, ['+919812345678']);
    });

    testWidgets('shows the number when the phone cannot place the call', (
      tester,
    ) async {
      final backend = _shopperWithOrder(deliveryId: 'd1')..canDial = false;
      backend.deliveries.deliveries['d1'] = const DeliveryModel(
        id: 'd1',
        orderId: 'order-xyz789',
        partnerId: 'partner-1',
        userId: 'uid-1',
        partnerName: 'Ravi Kumar',
        partnerPhone: '+919812345678',
        status: DeliveryStatus.accepted,
      );
      await pumpApp(tester, backend);
      await _openOrder(tester);

      await tapVisible(tester, find.text('CALL'));

      expect(find.text('Call +919812345678'), findsOneWidget);
    });

    testWidgets('keeps the partner back until they accept the order', (
      tester,
    ) async {
      final backend = _shopperWithOrder(deliveryId: 'd1');
      backend.deliveries.deliveries['d1'] = const DeliveryModel(
        id: 'd1',
        orderId: 'order-xyz789',
        partnerId: 'partner-1',
        userId: 'uid-1',
        partnerName: 'Ravi Kumar',
        partnerPhone: '+919812345678',
        currentLocation: GeoPoint(26.87, 75.79),
      );
      await pumpApp(tester, backend);
      await _openOrder(tester);

      expect(find.text('Ravi Kumar'), findsNothing);
      expect(find.text('CALL'), findsNothing);
      expect(find.text('tracking map'), findsOneWidget);
    });

    testWidgets('a pickup order has pickup steps, a slot, and no map', (
      tester,
    ) async {
      await pumpApp(
        tester,
        _shopperWithOrder(fulfilmentType: FulfilmentType.pickupPoint),
      );
      await _openOrder(tester);

      expect(find.text('tracking map'), findsNothing);
      expect(find.text('Collect Today, 4–6 PM'), findsOneWidget);
      expect(find.text('Ready'), findsOneWidget);
      expect(find.text('Collected'), findsOneWidget);
      expect(find.text('Show this code when you collect'), findsOneWidget);
      expect(find.text('Delivery fee'), findsNothing);
      expect(find.text('₹477'), findsNWidgets(2)); // item total and total
    });

    testWidgets('a cancelled order says why and shows no progress or code', (
      tester,
    ) async {
      final backend = _shopperWithOrder();
      backend.orders.update('order-xyz789', {
        'status': 'cancelled',
        'cancelMessage': 'Whole Wheat Atta is out of stock.',
      });
      await pumpApp(tester, backend);
      await _openOrder(tester);

      expect(find.text('Cancelled'), findsOneWidget);
      expect(find.text('Whole Wheat Atta is out of stock.'), findsOneWidget);
      expect(find.text('Packed'), findsNothing);
      expect(find.text('4821'), findsNothing);
      expect(find.text('tracking map'), findsNothing);
    });
  });

  group('Rate order', () {
    testWidgets('a delivered order can be rated, once', (tester) async {
      final backend = _shopperWithOrder(status: OrderStatus.delivered);
      await pumpApp(tester, backend);
      await _openOrder(tester);

      await tapVisible(tester, find.text('Rate this order'));
      expect(find.text('How was your order?'), findsOneWidget);
      await tapVisible(tester, find.byTooltip('4 stars'));
      await tester.enterText(find.byType(TextField), 'Quick delivery');
      await tapVisible(tester, find.text('Submit rating'));

      expect(backend.orders.ratings, [
        (orderId: 'order-xyz789', stars: 4, comment: 'Quick delivery'),
      ]);
      expect(find.text('How was your order?'), findsNothing);
      expect(find.text('Your rating'), findsOneWidget);
      expect(find.text('Quick delivery'), findsOneWidget);
      expect(find.text('Rate this order'), findsNothing);
    });

    testWidgets('needs at least one star', (tester) async {
      final backend = _shopperWithOrder(status: OrderStatus.delivered);
      await pumpApp(tester, backend);
      await _openOrder(tester);
      await tapVisible(tester, find.text('Rate this order'));

      await tapVisible(tester, find.text('Submit rating'));

      expect(backend.orders.ratings, isEmpty);
      expect(find.text('How was your order?'), findsOneWidget);
    });

    testWidgets('says so when the rating could not be saved', (tester) async {
      final backend = _shopperWithOrder(status: OrderStatus.delivered)
        ..orders.rateError = Exception('offline');
      await pumpApp(tester, backend);
      await _openOrder(tester);
      await tapVisible(tester, find.text('Rate this order'));
      await tapVisible(tester, find.byTooltip('5 stars'));

      await tapVisible(tester, find.text('Submit rating'));

      expect(
        find.textContaining('We could not save your rating'),
        findsOneWidget,
      );
      expect(find.text('How was your order?'), findsOneWidget);
    });

    testWidgets('an order that is not delivered cannot be rated', (
      tester,
    ) async {
      await pumpApp(
        tester,
        _shopperWithOrder(status: OrderStatus.outForDelivery),
      );
      await _openOrder(tester);

      expect(find.text('Rate this order'), findsNothing);
    });
  });

  group('Account', () {
    testWidgets('shows the number and lets the shopper set their name', (
      tester,
    ) async {
      final backend = TestBackend.withCustomer(addresses: [savedAddress()]);
      await pumpApp(tester, backend);
      await tapVisible(tester, _navTab('Account'));

      expect(find.text('+919876543210'), findsOneWidget);
      expect(find.text('Add your name'), findsOneWidget);

      await tapVisible(tester, find.byTooltip('Edit name'));
      await tester.enterText(find.byType(TextField), '  Asha Sharma ');
      await tapVisible(tester, find.text('Save'));

      expect(find.text('Asha Sharma'), findsOneWidget);
      expect(backend.users.users['uid-1']!.name, 'Asha Sharma');
    });

    testWidgets('cancelling the name dialog changes nothing', (tester) async {
      final backend = TestBackend.withCustomer(addresses: [savedAddress()]);
      await pumpApp(tester, backend);
      await tapVisible(tester, _navTab('Account'));

      await tapVisible(tester, find.byTooltip('Edit name'));
      await tester.enterText(find.byType(TextField), 'Asha');
      await tapVisible(tester, find.text('Cancel'));

      expect(find.text('Add your name'), findsOneWidget);
      expect(backend.users.users['uid-1']!.name, '');
    });

    testWidgets('Reorder puts a past order\'s items in the cart, on top of '
        'what is there', (tester) async {
      final backend = _shopperWithOrder(status: OrderStatus.delivered);
      backend.carts.carts['uid-1'] = const CartModel(
        userId: 'uid-1',
        items: [CartItem(productId: 'atta-5kg', qty: 1)],
      );
      await pumpApp(tester, backend);
      await tapVisible(tester, _navTab('Account'));

      expect(find.text('Recent Orders'), findsOneWidget);
      await tapVisible(tester, find.text('Reorder'));

      final cart = backend.carts.carts['uid-1']!;
      expect(cart.quantityOf('atta-5kg'), 3);
      expect(cart.quantityOf('maida-1kg'), 1);
      // Only ids and quantities were copied; today's prices apply.
      expect(find.text('Cart (4 items)'), findsOneWidget);
    });

    testWidgets('has no recent orders section before the first order', (
      tester,
    ) async {
      await pumpApp(
        tester,
        TestBackend.withCustomer(addresses: [savedAddress()]),
      );
      await tapVisible(tester, _navTab('Account'));

      expect(find.text('Recent Orders'), findsNothing);
      expect(find.text('Sign out'), findsOneWidget);
    });
  });
}
