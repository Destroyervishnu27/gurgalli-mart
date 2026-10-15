import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import 'fakes.dart';

Future<void> _signIn(WidgetTester tester, String email, String password) async {
  await tester.enterText(find.widgetWithText(TextField, 'Email'), email);
  await tester.enterText(find.widgetWithText(TextField, 'Password'), password);
  await tapVisible(tester, find.text('Sign in'));
}

Future<void> _typeReason(WidgetTester tester, String reason) async {
  await tester.enterText(find.byType(TextField).last, reason);
  await settle(tester);
}

void main() {
  group('signing in', () {
    testWidgets('a signed-out visitor sees only the login form', (
      tester,
    ) async {
      await pumpApp(tester, TestBackend(signedIn: false));

      expect(find.text('Gurgalli Admin'), findsOneWidget);
      expect(find.text('Dashboard'), findsNothing);
    });

    testWidgets('an admin signs in and lands on the dashboard', (tester) async {
      await pumpApp(tester, TestBackend(signedIn: false));

      await _signIn(
        tester,
        FakeAuthService.adminEmail,
        FakeAuthService.password,
      );

      expect(find.text('Live Orders'), findsOneWidget);
      expect(find.text(FakeAuthService.adminEmail), findsOneWidget);
    });

    testWidgets('a wrong password is refused', (tester) async {
      await pumpApp(tester, TestBackend(signedIn: false));

      await _signIn(tester, FakeAuthService.adminEmail, 'guess');

      expect(
        find.text('The email or password is not correct.'),
        findsOneWidget,
      );
      expect(find.text('Live Orders'), findsNothing);
    });

    testWidgets('an account without the admin claim is kept out', (
      tester,
    ) async {
      final backend = TestBackend(signedIn: false);
      await pumpApp(tester, backend);

      await _signIn(
        tester,
        FakeAuthService.staffEmail,
        FakeAuthService.password,
      );

      expect(find.text('This account is not an admin'), findsOneWidget);
      expect(find.text('Live Orders'), findsNothing);

      await tapVisible(tester, find.text('Sign out'));
      expect(find.text('Sign in'), findsOneWidget);
    });

    testWidgets('a password reset never says whether the account exists', (
      tester,
    ) async {
      final backend = TestBackend(signedIn: false);
      await pumpApp(tester, backend);

      await tester.enterText(
        find.widgetWithText(TextField, 'Email'),
        'someone@example.com',
      );
      await tapVisible(tester, find.text('Forgot password?'));

      expect(backend.auth.resetsSentTo, ['someone@example.com']);
      expect(
        find.textContaining('If that email has an account'),
        findsOneWidget,
      );
    });

    testWidgets('signing out returns to the login form', (tester) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);

      await tapVisible(tester, find.text('Sign out'));

      expect(backend.auth.signedOut, isTrue);
      expect(find.text('Sign in'), findsOneWidget);
    });
  });

  group('dashboard', () {
    testWidgets("shows today's numbers and the orders in progress", (
      tester,
    ) async {
      final backend = TestBackend()
        ..addOrder(id: 'order-aaa111')
        ..addOrder(
          id: 'order-bbb222',
          userId: 'sharma',
          type: AccountType.wholesaler,
          status: OrderStatus.packed,
          total: 6740,
        )
        ..addOrder(
          id: 'order-ccc333',
          status: OrderStatus.cancelled,
          total: 500,
        )
        ..addOrder(
          id: 'order-old444',
          status: OrderStatus.delivered,
          createdAt: testNow.subtract(const Duration(days: 2)),
        );
      await pumpApp(tester, backend);

      Finder kpi(String label, String value) => find.descendant(
        of: find.ancestor(of: find.text(label), matching: find.byType(Card)),
        matching: find.text(value),
      );
      expect(kpi('Orders today', '3'), findsOneWidget);
      // The cancelled order is not a sale.
      expect(kpi('Sales today', '₹6,972.50'), findsOneWidget);
      expect(kpi('Orders in progress', '2'), findsOneWidget);
      // One wholesaler and one partner have sent documents and wait.
      expect(kpi('Waiting for approval', '2'), findsOneWidget);
      // Milk is low and salt is out.
      expect(kpi('Low or out of stock', '2'), findsOneWidget);

      expect(find.text('#BBB222'), findsOneWidget);
      expect(find.text('Sharma Kirana'), findsOneWidget);
      expect(find.text('Wholesale'), findsOneWidget);
      expect(find.text('#CCC333'), findsNothing);
      expect(find.text('#OLD444'), findsNothing);
    });
  });

  group('orders', () {
    TestBackend withOrders() => TestBackend()
      ..addOrder(id: 'order-new111')
      ..addOrder(
        id: 'order-out222',
        status: OrderStatus.outForDelivery,
        partnerId: 'ravi',
      )
      ..addOrder(id: 'order-done33', status: OrderStatus.delivered);

    testWidgets('lists every order, and filters by status', (tester) async {
      await pumpApp(tester, withOrders());
      await openSection(tester, 'Orders');

      expect(find.text('#NEW111'), findsOneWidget);
      expect(find.text('#OUT222'), findsOneWidget);
      expect(find.text('Ravi Kumar'), findsOneWidget);
      expect(find.text('Unassigned'), findsNWidgets(2));

      await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Delivered'));

      expect(find.text('#DONE33'), findsOneWidget);
      expect(find.text('#NEW111'), findsNothing);
    });

    testWidgets('marks a new order packed', (tester) async {
      final backend = withOrders();
      await pumpApp(tester, backend);
      await openSection(tester, 'Orders');

      await tapVisible(tester, find.text('#NEW111'));
      expect(find.text('1 × Whole Wheat Atta'), findsOneWidget);
      await tapVisible(tester, find.text('Mark Packed'));

      expect(backend.calls, ['markPacked:order-new111']);
      expect(find.text('Marked as packed.'), findsOneWidget);
      expect(find.text('Mark Packed'), findsNothing);
    });

    testWidgets('assigns a partner, offering only those who can take it', (
      tester,
    ) async {
      final backend = withOrders();
      await pumpApp(tester, backend);
      await openSection(tester, 'Orders');

      await tapVisible(tester, find.text('#NEW111'));
      await tapVisible(tester, find.text('Assign Partner'));

      // Meena has not been approved, so she is not offered.
      expect(find.text('Meena'), findsNothing);
      await tapVisible(tester, find.text('On duty'));

      expect(backend.calls, ['assign:order-new111:ravi']);
      expect(find.text('Offered to Ravi Kumar.'), findsOneWidget);
      expect(find.text('Reassign Partner'), findsOneWidget);
    });

    testWidgets('cancels with a reason for the customer', (tester) async {
      final backend = withOrders();
      await pumpApp(tester, backend);
      await openSection(tester, 'Orders');

      await tapVisible(tester, find.text('#NEW111'));
      await tapVisible(tester, find.text('Cancel Order'));
      // No reason, no cancellation.
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Cancel order'),
            )
            .onPressed,
        isNull,
      );
      await _typeReason(tester, 'Item damaged in store');
      await tapVisible(
        tester,
        find.widgetWithText(FilledButton, 'Cancel order'),
      );

      expect(backend.calls, ['cancel:order-new111:Item damaged in store']);
      expect(find.text('Reason: Item damaged in store'), findsOneWidget);
      expect(find.text('Cancel Order'), findsNothing);
    });

    testWidgets('refunds a delivered order', (tester) async {
      final backend = withOrders();
      await pumpApp(tester, backend);
      await openSection(tester, 'Orders');

      await tapVisible(tester, find.text('#DONE33'));
      expect(find.text('Cancel Order'), findsNothing);
      await tapVisible(tester, find.text('Refund'));
      await _typeReason(tester, 'Wrong item delivered');
      await tapVisible(tester, find.text('Refund ₹232.50'));

      expect(backend.calls, ['refund:order-done33:Wrong item delivered']);
    });

    testWidgets('takes a pickup order from packed to handed over', (
      tester,
    ) async {
      final backend = TestBackend()
        ..addOrder(
          id: 'order-pick44',
          status: OrderStatus.packed,
          fulfilment: FulfilmentType.pickupPoint,
        );
      await pumpApp(tester, backend);
      await openSection(tester, 'Orders');

      expect(find.text('Pickup'), findsOneWidget);
      await tapVisible(tester, find.text('#PICK44'));
      // A pickup order needs no delivery partner.
      expect(find.text('Assign Partner'), findsNothing);
      await tapVisible(tester, find.text('Ready to Collect'));
      expect(find.text('Ready to collect'), findsWidgets);

      await tapVisible(
        tester,
        find.widgetWithText(OutlinedButton, 'Hand Over'),
      );
      await tester.enterText(find.byType(TextField).last, '4821');
      await tapVisible(tester, find.widgetWithText(FilledButton, 'Hand Over'));

      expect(backend.calls, [
        'markReady:order-pick44',
        'completePickup:order-pick44:4821',
      ]);
      expect(find.text('Order collected.'), findsOneWidget);
      expect(find.text('Collected'), findsWidgets);
    });

    testWidgets("shows the backend's reason when it refuses", (tester) async {
      final backend = withOrders()
        ..nextError = Refused('That partner is busy with another order.');
      await pumpApp(tester, backend);
      await openSection(tester, 'Orders');

      await tapVisible(tester, find.text('#NEW111'));
      await tapVisible(tester, find.text('Assign Partner'));
      await tapVisible(tester, find.text('On duty'));

      expect(
        find.text('That partner is busy with another order.'),
        findsOneWidget,
      );
      expect(find.text('Assign Partner'), findsOneWidget);
    });
  });

  group('catalogue', () {
    testWidgets('lists what was entered for both kinds of buyer', (
      tester,
    ) async {
      await pumpApp(tester, TestBackend());
      await openSection(tester, 'Catalogue');

      expect(find.text('Whole Wheat Atta (5 kg)'), findsOneWidget);
      expect(find.text('₹250'), findsOneWidget);
      expect(find.text('15%'), findsOneWidget);
      expect(find.text('₹180'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      // A fixed discount reads as rupees.
      expect(find.text('₹2'), findsOneWidget);
      expect(find.text('Grocery & Staples'), findsNWidgets(2));
    });

    testWidgets('searches by name', (tester) async {
      await pumpApp(tester, TestBackend());
      await openSection(tester, 'Catalogue');

      await tester.enterText(find.byType(TextField), 'milk');
      await settle(tester);

      expect(find.text('Toned Milk (500 ml)'), findsOneWidget);
      expect(find.text('Whole Wheat Atta (5 kg)'), findsNothing);
    });

    Future<void> fillNewProduct(WidgetTester tester) async {
      await tapVisible(tester, find.text('Add Product'));
      await tester.enterText(field('Product Name'), 'Basmati Rice');
      await tapVisible(tester, find.byKey(const ValueKey('category')));
      await tester.tap(find.text('Grocery & Staples').last);
      await settle(tester);
      await tester.enterText(field('Pack Size'), '5 kg');
      await tester.enterText(field('Stock'), '60');
      await tester.enterText(field('MRP (₹)'), '650');
      await tester.enterText(field('Discount Value'), '20');
      await tester.enterText(field('Wholesale Price (₹)'), '520');
      await tester.enterText(field('Minimum Order Quantity'), '6');
      await tester.enterText(field('Purchase Price (₹)'), '480');
    }

    testWidgets('adds a product with its pricing in one save', (tester) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);
      await openSection(tester, 'Catalogue');

      await fillNewProduct(tester);
      await tapVisible(tester, find.text('Save Product'));

      expect(backend.calls, ['saveProduct:new-product']);
      final product = backend.products.last;
      expect(product.name, 'Basmati Rice');
      expect(product.category, 'grocery');
      expect(product.packSize, '5 kg');
      expect(product.stock, 60);
      final pricing = backend.pricing['new-product']!;
      expect(pricing.mrp, 650);
      expect(pricing.discountType, DiscountType.percent);
      expect(pricing.discountValue, 20);
      expect(pricing.wholesalePrice, 520);
      expect(pricing.wholesaleMinQty, 6);
      expect(pricing.purchasePrice, 480);
      // Back on the list, with the new product in it.
      expect(find.text('Basmati Rice saved.'), findsOneWidget);
      expect(find.text('Basmati Rice (5 kg)'), findsOneWidget);
    });

    testWidgets('refuses pricing that makes no sense', (tester) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);
      await openSection(tester, 'Catalogue');

      await fillNewProduct(tester);
      await tester.enterText(field('Discount Value'), '120');
      await tester.enterText(field('Wholesale Price (₹)'), '700');
      await tapVisible(tester, find.text('Save Product'));

      expect(find.text('A percentage cannot be over 100'), findsOneWidget);
      expect(find.text('Cannot be more than the MRP'), findsOneWidget);
      expect(backend.calls, isEmpty);
    });

    testWidgets('needs a name, a category, an MRP, and a wholesale price', (
      tester,
    ) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);
      await openSection(tester, 'Catalogue');

      await tapVisible(tester, find.text('Add Product'));
      await tapVisible(tester, find.text('Save Product'));

      expect(find.text('Required'), findsNWidgets(2));
      expect(find.text('Enter the MRP'), findsOneWidget);
      expect(find.text('Enter the wholesale price'), findsOneWidget);
      expect(backend.calls, isEmpty);
    });

    testWidgets('uploads a product image under the product', (tester) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);
      await openSection(tester, 'Catalogue');

      await tapVisible(tester, find.text('Add Product'));
      await tapVisible(tester, find.text('Add Image'));

      expect(backend.uploads.single.path, 'products/new-product/1-photo.jpg');
      expect(find.text('Image 1'), findsOneWidget);
    });

    testWidgets('refuses a file that is not a photo', (tester) async {
      final backend = TestBackend()
        ..pickedDocument = PickedDocument(
          name: 'price-list.pdf',
          bytes: Uint8List(10),
          contentType: 'application/pdf',
        );
      await pumpApp(tester, backend);
      await openSection(tester, 'Catalogue');

      await tapVisible(tester, find.text('Add Product'));
      await tapVisible(tester, find.text('Add Image'));

      expect(find.text('Choose a photo: JPG, PNG, or WebP.'), findsOneWidget);
      expect(backend.uploads, isEmpty);
    });

    testWidgets('edits a product, starting from what was saved', (
      tester,
    ) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);
      await openSection(tester, 'Catalogue');

      await tapVisible(tester, find.text('Whole Wheat Atta (5 kg)'));
      expect(find.text('Edit Product'), findsOneWidget);
      expect(
        tester.widget<TextFormField>(field('MRP (₹)')).controller!.text,
        '250',
      );
      expect(
        tester
            .widget<TextFormField>(field('Wholesale Price (₹)'))
            .controller!
            .text,
        '180',
      );

      await tester.enterText(field('Wholesale Price (₹)'), '175');
      await tapVisible(tester, find.text('Save Product'));

      expect(backend.calls, ['saveProduct:atta']);
      expect(backend.pricing['atta']!.wholesalePrice, 175);
      expect(backend.pricing['atta']!.mrp, 250);
      expect(backend.products.last.subCategory, 'flour');
    });

    testWidgets('deletes a product after asking', (tester) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);
      await openSection(tester, 'Catalogue');

      await tapVisible(tester, find.text('Salt'));
      await tapVisible(tester, find.widgetWithText(OutlinedButton, 'Delete'));
      await tapVisible(tester, find.widgetWithText(FilledButton, 'Delete'));

      expect(backend.calls, ['deleteProduct:salt']);
      expect(find.text('Salt'), findsNothing);
    });
  });
}
