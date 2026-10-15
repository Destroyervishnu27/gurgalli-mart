import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import 'fakes.dart';

TestBackend _shopper([List<CartItem> cart = const []]) {
  final backend = TestBackend.withCustomer(addresses: [savedAddress()]);
  if (cart.isNotEmpty) {
    backend.carts.carts['uid-1'] = CartModel(userId: 'uid-1', items: cart);
  }
  return backend;
}

/// 2 × atta at ₹212.50 and 1 × maida at ₹52: ₹477 of items.
const _bigCart = [
  CartItem(productId: 'atta-5kg', qty: 2),
  CartItem(productId: 'maida-1kg', qty: 1),
];

Finder _navTab(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

List<String> _results(WidgetTester tester) => [
  for (final card in tester.widgetList<ProductCard>(find.byType(ProductCard)))
    card.product.name,
];

Future<void> _openSearch(WidgetTester tester) =>
    tapVisible(tester, find.byType(TextField));

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await settle(tester); // longer than the 350 ms typing pause
}

Future<void> _applyFromCart(WidgetTester tester, String code) async {
  await tapVisible(tester, _navTab('Cart'));
  await tapVisible(tester, find.text('Apply coupon'));
  await tapVisible(
    tester,
    find.descendant(
      of: find.widgetWithText(ListTile, code),
      matching: find.text('APPLY'),
    ),
  );
}

void main() {
  group('Search', () {
    testWidgets('opens from Home with trending searches and a prompt', (
      tester,
    ) async {
      await pumpApp(tester, _shopper());
      await _openSearch(tester);

      expect(find.text('Trending Searches'), findsOneWidget);
      expect(find.text('Atta'), findsOneWidget);
      expect(find.text('Rice'), findsOneWidget);
      expect(find.text('Type at least two letters to search.'), findsOneWidget);
      expect(find.byType(ProductCard), findsNothing);
    });

    testWidgets('finds products by the start of a word in the name, with '
        'their resolved prices', (tester) async {
      await pumpApp(tester, _shopper());
      await _openSearch(tester);

      await _type(tester, 'att');

      expect(find.text('Results'), findsOneWidget);
      expect(_results(tester), ['Whole Wheat Atta']);
      expect(find.text('₹212.50'), findsOneWidget);
    });

    testWidgets('needs every typed word to match', (tester) async {
      await pumpApp(tester, _shopper());
      await _openSearch(tester);

      await _type(tester, 'whe att');
      expect(_results(tester), ['Whole Wheat Atta']);

      await _type(tester, 'rice att');
      expect(_results(tester), isEmpty);
      expect(find.text('Nothing found for “rice att”.'), findsOneWidget);
    });

    testWidgets('a trending chip searches for that term', (tester) async {
      await pumpApp(tester, _shopper());
      await _openSearch(tester);

      await tapVisible(tester, find.text('Rice'));

      expect(_results(tester), ['Basmati Rice']);
    });

    testWidgets('a result can be added to the cart', (tester) async {
      final backend = _shopper();
      await pumpApp(tester, backend);
      await _openSearch(tester);
      await _type(tester, 'sham');

      await tapVisible(tester, find.text('ADD'));

      expect(backend.carts.carts['uid-1']!.quantityOf('shampoo-340'), 1);
    });

    testWidgets('one letter is not searched, and clearing resets', (
      tester,
    ) async {
      await pumpApp(tester, _shopper());
      await _openSearch(tester);

      await _type(tester, 'a');
      expect(find.text('Type at least two letters to search.'), findsOneWidget);

      await _type(tester, 'rice');
      expect(_results(tester), ['Basmati Rice']);
      await tapVisible(tester, find.byTooltip('Clear search'));
      expect(find.byType(ProductCard), findsNothing);
      expect(find.text('Type at least two letters to search.'), findsOneWidget);
    });

    testWidgets('says so when the search fails', (tester) async {
      final backend = _shopper()..products.searchError = Exception('offline');
      await pumpApp(tester, backend);
      await _openSearch(tester);

      await _type(tester, 'atta');

      expect(
        find.textContaining('We could not search right now'),
        findsOneWidget,
      );
    });
  });

  group('Offers', () {
    testWidgets('lists only coupons that can be used now', (tester) async {
      await pumpApp(tester, _shopper());
      await tapVisible(tester, _navTab('Account'));
      await tapVisible(tester, find.text('Offers & coupons'));

      expect(find.text('Offers & Wallet'), findsOneWidget);
      expect(find.text('WELCOME50'), findsOneWidget);
      expect(find.textContaining('₹50 off orders above ₹300'), findsOneWidget);
      expect(find.text('SAVE10'), findsOneWidget);
      expect(find.text('DIWALI25'), findsNothing); // expired
      expect(find.text('STAFF'), findsNothing); // switched off
      // No wallet balance is shown, because there is no wallet yet.
      expect(find.textContaining('coming in a later version'), findsOneWidget);
    });

    testWidgets('says so when there are no coupons', (tester) async {
      final backend = _shopper()..coupons.coupons = const [];
      await pumpApp(tester, backend);
      await tapVisible(tester, _navTab('Account'));
      await tapVisible(tester, find.text('Offers & coupons'));

      expect(find.textContaining('No coupons right now'), findsOneWidget);
    });

    testWidgets('applying a coupon from the cart previews the saving', (
      tester,
    ) async {
      await pumpApp(tester, _shopper(_bigCart));
      await _applyFromCart(tester, 'WELCOME50');

      expect(find.text('WELCOME50 applied'), findsOneWidget);
      expect(find.text('Coupon WELCOME50'), findsOneWidget);
      expect(find.text('−₹50'), findsOneWidget);
      expect(find.text('₹447'), findsOneWidget); // 477 - 50 + 20
    });

    testWidgets('a percentage coupon takes its share off the items', (
      tester,
    ) async {
      await pumpApp(tester, _shopper(_bigCart));
      await _applyFromCart(tester, 'SAVE10');

      expect(find.text('−₹47.70'), findsOneWidget);
      expect(find.text('₹449.30'), findsOneWidget);
    });

    testWidgets('below the minimum order it gives nothing and says what is '
        'missing', (tester) async {
      await pumpApp(
        tester,
        _shopper(const [CartItem(productId: 'maida-1kg', qty: 1)]),
      );
      await _applyFromCart(tester, 'WELCOME50');

      expect(find.text('Add ₹248 more to use this coupon'), findsOneWidget);
      expect(find.text('Coupon WELCOME50'), findsNothing);
      expect(find.text('₹72'), findsOneWidget); // 52 + 20, undiscounted
    });

    testWidgets('a coupon can be removed', (tester) async {
      await pumpApp(tester, _shopper(_bigCart));
      await _applyFromCart(tester, 'WELCOME50');

      await tapVisible(tester, find.text('Remove'));

      expect(find.text('Apply coupon'), findsOneWidget);
      expect(find.text('₹497'), findsOneWidget);
    });

    testWidgets('the applied coupon is marked on the offers screen', (
      tester,
    ) async {
      await pumpApp(tester, _shopper(_bigCart));
      await _applyFromCart(tester, 'WELCOME50');

      await tapVisible(tester, _navTab('Account'));
      await tapVisible(tester, find.text('Offers & coupons'));

      expect(find.text('APPLIED'), findsOneWidget);
      expect(find.text('APPLY'), findsOneWidget); // SAVE10 only
    });

    testWidgets('the code is sent with the order, and the server\'s discount '
        'is what the confirmation shows', (tester) async {
      final backend = _shopper(_bigCart);
      await pumpApp(tester, backend);
      await _applyFromCart(tester, 'WELCOME50');
      await tapVisible(tester, find.text('Proceed to Checkout'));
      await tapVisible(tester, find.text('Continue to Checkout'));
      expect(find.text('−₹50'), findsOneWidget);

      await tapVisible(tester, find.text('Place Order · ₹447'));

      expect(backend.orders.placed.single.couponCode, 'WELCOME50');
      expect(find.text('Order confirmed'), findsOneWidget);
      expect(find.text('Coupon WELCOME50'), findsOneWidget);
      expect(find.text('−₹50'), findsOneWidget);
      expect(find.text('Keep ₹447 ready to pay in cash'), findsOneWidget);
    });

    testWidgets('the coupon is not carried over to the next order', (
      tester,
    ) async {
      final backend = _shopper(_bigCart);
      await pumpApp(tester, backend);
      await _applyFromCart(tester, 'WELCOME50');
      await tapVisible(tester, find.text('Proceed to Checkout'));
      await tapVisible(tester, find.text('Continue to Checkout'));
      await tapVisible(tester, find.text('Place Order · ₹447'));
      await tapVisible(tester, find.text('Continue shopping'));

      backend.carts.replace(
        'uid-1',
        const CartModel(userId: 'uid-1', items: _bigCart),
      );
      await settle(tester);
      await tapVisible(tester, _navTab('Cart'));

      expect(find.text('Apply coupon'), findsOneWidget);
      expect(find.text('₹497'), findsOneWidget);
    });

    testWidgets('an order with no coupon sends no code', (tester) async {
      final backend = _shopper(_bigCart);
      await pumpApp(tester, backend);
      await tapVisible(tester, _navTab('Cart'));
      await tapVisible(tester, find.text('Proceed to Checkout'));
      await tapVisible(tester, find.text('Continue to Checkout'));
      await tapVisible(tester, find.text('Place Order · ₹497'));

      expect(backend.orders.placed.single.couponCode, isNull);
      expect(find.textContaining('Coupon'), findsNothing);
    });
  });
}
