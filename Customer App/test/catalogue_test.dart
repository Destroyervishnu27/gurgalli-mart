import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:theMart_shared/the_mart_shared.dart';

import 'fakes.dart';

/// A signed-in customer with a serviceable address: the app opens on Home.
TestBackend _shopper() => TestBackend.withCustomer(addresses: [savedAddress()]);

Finder _card(String productName) =>
    find.widgetWithText(ProductCard, productName);

Finder _inCard(String productName, Finder matching) =>
    find.descendant(of: _card(productName), matching: matching);

/// The product names shown, top-left to bottom-right.
List<String> _productOrder(WidgetTester tester) => [
  for (final card in tester.widgetList<ProductCard>(find.byType(ProductCard)))
    card.product.name,
];

void main() {
  group('Home', () {
    testWidgets('shows the address, banners, categories, and deals', (
      tester,
    ) async {
      await pumpApp(tester, _shopper());

      expect(find.text('THE MART'), findsOneWidget);
      expect(find.text('Home - Mahesh Nagar, Jaipur'), findsOneWidget);
      expect(find.text('Groceries in minutes'), findsOneWidget);
      expect(find.text('Shop by Category'), findsOneWidget);
      expect(find.text('Grocery & Staples'), findsOneWidget);
      expect(find.text('Personal & Baby Care'), findsOneWidget);
      expect(find.text('Best Deals For You'), findsOneWidget);
      // Only the products the admin featured are deals.
      expect(_card('Whole Wheat Atta'), findsOneWidget);
      expect(_card('Basmati Rice'), findsOneWidget);
      expect(_card('Maida'), findsNothing);
    });

    testWidgets('shows the server-resolved price: final price, struck '
        'MRP, and discount', (tester) async {
      await pumpApp(tester, _shopper());

      expect(_inCard('Whole Wheat Atta', find.text('₹212.50')), findsOneWidget);
      expect(_inCard('Whole Wheat Atta', find.text('15% OFF')), findsOneWidget);
      final mrp = tester.widget<Text>(
        _inCard('Whole Wheat Atta', find.text('₹250')),
      );
      expect(mrp.style?.decoration, TextDecoration.lineThrough);
    });

    testWidgets('asks the server for prices by product id only', (
      tester,
    ) async {
      final backend = _shopper();
      await pumpApp(tester, backend);

      expect(backend.prices.requests, [
        ['atta-5kg', 'basmati-5kg'],
      ]);
    });

    testWidgets('has no retail/wholesale toggle', (tester) async {
      await pumpApp(tester, _shopper());

      expect(find.textContaining('Wholesale'), findsNothing);
      expect(find.byType(Switch), findsNothing);
    });

    testWidgets('a category tile opens Categories on that category', (
      tester,
    ) async {
      await pumpApp(tester, _shopper());

      await tapVisible(tester, find.text('Personal & Baby Care'));

      expect(find.text('Bath & Body'), findsOneWidget);
      expect(_card('Shampoo'), findsOneWidget);
      expect(_card('Whole Wheat Atta'), findsNothing);
    });

    testWidgets('tapping the address goes to change the delivery location', (
      tester,
    ) async {
      await pumpApp(tester, _shopper());

      await tapVisible(tester, find.text('Home - Mahesh Nagar, Jaipur'));

      expect(find.text('Set your location'), findsOneWidget);
    });
  });

  group('cart', () {
    testWidgets('ADD puts the product in the saved cart and on the badge', (
      tester,
    ) async {
      final backend = _shopper();
      await pumpApp(tester, backend);

      await tapVisible(tester, _inCard('Whole Wheat Atta', find.text('ADD')));

      final saved = backend.carts.carts['uid-1']!;
      expect(saved.quantityOf('atta-5kg'), 1);
      // The cart holds ids and quantities, never a price.
      expect(saved.toMap()['items'], [
        {'productId': 'atta-5kg', 'qty': 1},
      ]);
      expect(_inCard('Whole Wheat Atta', find.text('ADD')), findsNothing);
      expect(_inCard('Whole Wheat Atta', find.text('1')), findsOneWidget);

      await tapVisible(tester, find.text('Cart'));
      expect(find.textContaining('1 item in your cart'), findsOneWidget);
    });

    testWidgets('the stepper changes the quantity and removes at zero', (
      tester,
    ) async {
      final backend = _shopper();
      await pumpApp(tester, backend);
      await tapVisible(tester, _inCard('Whole Wheat Atta', find.text('ADD')));

      await tapVisible(
        tester,
        _inCard('Whole Wheat Atta', find.byIcon(Icons.add)),
      );
      expect(backend.carts.carts['uid-1']!.quantityOf('atta-5kg'), 2);

      await tapVisible(
        tester,
        _inCard('Whole Wheat Atta', find.byIcon(Icons.remove)),
      );
      await tapVisible(
        tester,
        _inCard('Whole Wheat Atta', find.byIcon(Icons.remove)),
      );
      expect(backend.carts.carts['uid-1']!.isEmpty, isTrue);
      expect(_inCard('Whole Wheat Atta', find.text('ADD')), findsOneWidget);
    });

    testWidgets('a returning shopper sees their saved cart', (tester) async {
      final backend = _shopper();
      backend.carts.carts['uid-1'] = const CartModel(
        userId: 'uid-1',
        items: [CartItem(productId: 'basmati-5kg', qty: 3)],
      );
      await pumpApp(tester, backend);

      expect(_inCard('Basmati Rice', find.text('3')), findsOneWidget);
      expect(_inCard('Basmati Rice', find.text('ADD')), findsNothing);
    });

    testWidgets('says so and undoes the change when saving fails', (
      tester,
    ) async {
      final backend = _shopper()..carts.saveError = Exception('offline');
      await pumpApp(tester, backend);

      await tapVisible(tester, _inCard('Whole Wheat Atta', find.text('ADD')));

      expect(
        find.textContaining('We could not update your cart'),
        findsOneWidget,
      );
      expect(_inCard('Whole Wheat Atta', find.text('ADD')), findsOneWidget);
      expect(backend.carts.carts, isEmpty);
    });

    testWidgets('a product cannot be added until its price has arrived', (
      tester,
    ) async {
      final backend = _shopper()..prices.error = Exception('offline');
      await pumpApp(tester, backend);

      expect(
        _inCard('Whole Wheat Atta', find.textContaining('₹')),
        findsNothing,
      );
      await tapVisible(tester, _inCard('Whole Wheat Atta', find.text('ADD')));
      expect(backend.carts.carts, isEmpty);
    });
  });

  group('Categories', () {
    Future<void> openCategories(WidgetTester tester) async {
      await tapVisible(tester, find.text('Categories'));
    }

    testWidgets('opens on the first category and its first sub-category', (
      tester,
    ) async {
      await pumpApp(tester, _shopper());
      await openCategories(tester);

      expect(find.text('Atta & Flours'), findsOneWidget);
      expect(find.text('Rice'), findsOneWidget);
      expect(_productOrder(tester), ['Whole Wheat Atta', 'Maida']);
      expect(_inCard('Maida', find.text('₹52')), findsOneWidget);
      // No discount, so no struck-through MRP and no badge.
      expect(_inCard('Maida', find.textContaining('OFF')), findsNothing);
    });

    testWidgets('a sub-category chip switches the products', (tester) async {
      await pumpApp(tester, _shopper());
      await openCategories(tester);

      await tapVisible(tester, find.text('Rice'));

      expect(_productOrder(tester), ['Basmati Rice']);
    });

    testWidgets('the rail switches category and resets the sub-category', (
      tester,
    ) async {
      await pumpApp(tester, _shopper());
      await openCategories(tester);
      await tapVisible(tester, find.text('Rice'));

      await tapVisible(tester, find.text('Personal & Baby Care'));

      expect(find.text('Bath & Body'), findsOneWidget);
      expect(find.text('Rice'), findsNothing);
      expect(_productOrder(tester), ['Bathing Soap', 'Shampoo']);
    });

    testWidgets('an out-of-stock product cannot be added', (tester) async {
      await pumpApp(tester, _shopper());
      await openCategories(tester);
      await tapVisible(tester, find.text('Personal & Baby Care'));

      expect(
        _inCard('Bathing Soap', find.text('Out of stock')),
        findsOneWidget,
      );
      expect(_inCard('Bathing Soap', find.text('ADD')), findsNothing);
      expect(_inCard('Shampoo', find.text('ADD')), findsOneWidget);
    });
  });

  group('product list', () {
    Future<void> openAttaList(WidgetTester tester) async {
      await tapVisible(tester, find.text('Categories'));
      await tapVisible(tester, find.text('Filter and sort Atta & Flours'));
    }

    testWidgets('"See all" opens the deals, sortable by price', (tester) async {
      await pumpApp(tester, _shopper());

      await tapVisible(tester, find.text('See all').last);
      expect(_productOrder(tester), ['Basmati Rice', 'Whole Wheat Atta']);

      await tapVisible(tester, find.textContaining('Sort:'));
      await tapVisible(tester, find.text('Price: low to high').last);
      expect(_productOrder(tester), ['Whole Wheat Atta', 'Basmati Rice']);

      await tapVisible(tester, find.textContaining('Sort:'));
      await tapVisible(tester, find.text('Price: high to low').last);
      expect(_productOrder(tester), ['Basmati Rice', 'Whole Wheat Atta']);
    });

    testWidgets('sorts by biggest discount using resolved prices', (
      tester,
    ) async {
      await pumpApp(tester, _shopper());
      await openAttaList(tester);
      expect(_productOrder(tester), ['Maida', 'Whole Wheat Atta']);

      await tapVisible(tester, find.textContaining('Sort:'));
      await tapVisible(tester, find.text('Biggest discount').last);

      expect(_productOrder(tester), ['Whole Wheat Atta', 'Maida']);
    });

    testWidgets('"On offer" hides products with no discount', (tester) async {
      await pumpApp(tester, _shopper());
      await openAttaList(tester);

      await tapVisible(tester, find.text('On offer'));

      expect(_productOrder(tester), ['Whole Wheat Atta']);
    });

    testWidgets('"In stock" hides products that are out of stock', (
      tester,
    ) async {
      final backend = _shopper();
      await pumpApp(tester, backend);
      await tapVisible(tester, find.text('Categories'));
      await tapVisible(tester, find.text('Personal & Baby Care'));
      await tapVisible(tester, find.text('Filter and sort Bath & Body'));
      expect(_productOrder(tester), ['Bathing Soap', 'Shampoo']);

      await tapVisible(tester, find.text('In stock'));

      expect(_productOrder(tester), ['Shampoo']);
    });
  });

  group('product detail', () {
    Future<void> openAtta(WidgetTester tester) async {
      await tapVisible(tester, _inCard('Whole Wheat Atta', find.text('5 kg')));
    }

    testWidgets('shows the product with only the resolved price', (
      tester,
    ) async {
      await pumpApp(tester, _shopper());
      await openAtta(tester);

      expect(find.text('Product Details'), findsOneWidget);
      expect(find.text('Whole Wheat Atta'), findsOneWidget);
      expect(find.text('Stone-ground whole wheat flour.'), findsOneWidget);
      expect(find.text('₹212.50'), findsOneWidget);
      expect(find.text('₹250'), findsOneWidget);
      expect(find.text('15% OFF'), findsOneWidget);
      expect(find.text('Add to Cart — ₹212.50'), findsOneWidget);
    });

    testWidgets('adds to the cart, then offers the quantity and the cart', (
      tester,
    ) async {
      final backend = _shopper();
      await pumpApp(tester, backend);
      await openAtta(tester);

      await tapVisible(tester, find.text('Add to Cart — ₹212.50'));
      expect(backend.carts.carts['uid-1']!.quantityOf('atta-5kg'), 1);
      expect(find.text('1 in cart'), findsOneWidget);

      await tapVisible(tester, find.byTooltip('Increase quantity'));
      expect(find.text('2 in cart'), findsOneWidget);

      await tapVisible(tester, find.text('View Cart'));
      expect(find.textContaining('2 items in your cart'), findsOneWidget);
    });

    testWidgets('an out-of-stock product cannot be added', (tester) async {
      final backend = _shopper();
      await pumpApp(tester, backend);
      await tapVisible(tester, find.text('Personal & Baby Care'));
      await tapVisible(tester, _inCard('Bathing Soap', find.text('Pack of 4')));

      expect(find.text('Product Details'), findsOneWidget);
      await tapVisible(tester, find.widgetWithText(AppButton, 'Out of stock'));
      expect(backend.carts.carts, isEmpty);
    });
  });

  testWidgets('prices are dropped at sign-out and fetched again for the next '
      'shopper', (tester) async {
    final backend = _shopper();
    await pumpApp(tester, backend);
    expect(backend.prices.requests, hasLength(1));

    await tapVisible(tester, find.text('Account'));
    await tapVisible(tester, find.text('Sign out'));
    expect(find.text('Welcome to The Mart'), findsOneWidget);

    // Someone else signs in on the same phone and reaches Home.
    await tester.enterText(find.byType(TextField), '9876543210');
    await tapVisible(tester, find.text('Continue'));
    await tester.enterText(find.byType(TextField), '123456');
    await settle(tester);
    await tapVisible(tester, find.text('Use my current location'));
    await tapVisible(tester, find.text('Confirm location'));
    await tester.enterText(
      find.widgetWithText(TextFormField, 'House / flat / building'),
      'Flat 4B',
    );
    await tapVisible(tester, find.text('Save address'));

    expect(find.text('Shop by Category'), findsOneWidget);
    // Nothing cached for the first shopper was reused: prices were asked
    // for again.
    expect(backend.prices.requests, hasLength(2));
    expect(_inCard('Whole Wheat Atta', find.text('₹212.50')), findsOneWidget);
  });
}
