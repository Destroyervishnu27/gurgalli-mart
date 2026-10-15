import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_buyer/src/buyer_config.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import 'fakes.dart';

PickedDocument _licence({int bytes = 1024}) => PickedDocument(
  name: 'licence.pdf',
  bytes: Uint8List(bytes),
  contentType: 'application/pdf',
);

Finder _field(String label) => find.widgetWithText(TextFormField, label);

Finder _navTab(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

Finder _card(String productName) =>
    find.widgetWithText(ProductCard, productName);

Finder _inCard(String productName, Finder matching) =>
    find.descendant(of: _card(productName), matching: matching);

Future<void> _signIn(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField), '9876543210');
  await tapVisible(tester, find.text('Continue'));
  await tester.enterText(find.byType(TextField), '123456');
  await settle(tester);
}

Future<void> _fillBusinessForm(WidgetTester tester) async {
  await tester.enterText(_field('Business / Shop Name'), 'Sharma Kirana Store');
  await tester.enterText(_field('Business Address'), '12 Shanti Path, Jaipur');
}

void main() {
  group('Wholesaler onboarding', () {
    testWidgets('the login screen points retail shoppers to the other app', (
      tester,
    ) async {
      final backend = TestBackend()..config = BuyerAppConfig.wholesaler;
      await pumpApp(tester, backend);

      expect(
        find.text('Shopping for your home? Get “Gurgalli Mart” app.'),
        findsOneWidget,
      );
      expect(find.textContaining('Buying in bulk'), findsNothing);
    });

    testWidgets('a new wholesaler is created as pending and asked for '
        'business details', (tester) async {
      final backend = TestBackend()..config = BuyerAppConfig.wholesaler;
      await pumpApp(tester, backend);

      await _signIn(tester);

      expect(find.text('Tell us about your business'), findsOneWidget);
      final created = backend.users.users.values.single;
      expect(created.accountType, AccountType.wholesaler);
      expect(created.wholesaleApprovalStatus, WholesaleApprovalStatus.pending);
      // Nothing about prices or delivery is asked for or fetched yet.
      expect(backend.prices.requests, isEmpty);
      expect(backend.serviceability.checked, isEmpty);
    });

    testWidgets('needs the name, the address, and a document', (tester) async {
      final backend = wholesalerBackend(
        status: WholesaleApprovalStatus.pending,
        withDetails: false,
      );
      await pumpApp(tester, backend);

      await tapVisible(tester, find.text('Submit for Approval'));
      expect(find.text('Required'), findsNWidgets(2));

      await _fillBusinessForm(tester);
      await tapVisible(tester, find.text('Submit for Approval'));

      expect(
        find.text('Upload a document so we can verify you.'),
        findsOneWidget,
      );
      expect(backend.users.submissions, isEmpty);
    });

    testWidgets('rejects a GSTIN that is not 15 letters and digits', (
      tester,
    ) async {
      final backend = wholesalerBackend(
        status: WholesaleApprovalStatus.pending,
        withDetails: false,
      )..pickedDocument = _licence();
      await pumpApp(tester, backend);
      await _fillBusinessForm(tester);
      await tester.enterText(_field('GSTIN (optional)'), '08ABC');

      await tapVisible(tester, find.text('Submit for Approval'));

      expect(find.text('A GSTIN has 15 letters and digits'), findsOneWidget);
      expect(backend.users.submissions, isEmpty);
    });

    testWidgets('refuses a document over 10 MB', (tester) async {
      final backend = wholesalerBackend(
        status: WholesaleApprovalStatus.pending,
        withDetails: false,
      )..pickedDocument = _licence(bytes: maxDocumentBytes + 1);
      await pumpApp(tester, backend);

      await tapVisible(
        tester,
        find.text('Shop license / GST certificate / ID proof'),
      );

      expect(find.textContaining('too large'), findsOneWidget);
      expect(find.text('licence.pdf'), findsNothing);
    });

    testWidgets('uploads the document to the wholesaler\'s own folder and '
        'sends the details for review', (tester) async {
      final backend = wholesalerBackend(
        status: WholesaleApprovalStatus.pending,
        withDetails: false,
      )..pickedDocument = _licence();
      await pumpApp(tester, backend);
      await _fillBusinessForm(tester);
      await tester.enterText(_field('GSTIN (optional)'), '08abcde1234f1z5');
      await tapVisible(
        tester,
        find.text('Shop license / GST certificate / ID proof'),
      );
      expect(find.text('licence.pdf'), findsOneWidget);

      await tapVisible(tester, find.text('Submit for Approval'));

      expect(backend.storage.uploads.single, (
        path: 'users/uid-1/business-docs/licence.pdf',
        bytes: 1024,
        contentType: 'application/pdf',
      ));
      final saved = backend.users.users['uid-1']!;
      expect(saved.businessName, 'Sharma Kirana Store');
      expect(saved.gstin, '08ABCDE1234F1Z5');
      expect(saved.businessAddress, '12 Shanti Path, Jaipur');
      expect(
        saved.businessDocUrl,
        'https://storage.test/users/uid-1/business-docs/licence.pdf',
      );
      expect(backend.users.submissions.single.resubmitting, isFalse);
      // The app cannot approve itself.
      expect(saved.wholesaleApprovalStatus, WholesaleApprovalStatus.pending);
      expect(find.text('Your account is under review'), findsOneWidget);
    });

    testWidgets('says so and stays on the form when sending fails', (
      tester,
    ) async {
      final backend = wholesalerBackend(
        status: WholesaleApprovalStatus.pending,
        withDetails: false,
      )..pickedDocument = _licence();
      backend.storage.error = Exception('offline');
      await pumpApp(tester, backend);
      await _fillBusinessForm(tester);
      await tapVisible(
        tester,
        find.text('Shop license / GST certificate / ID proof'),
      );

      await tapVisible(tester, find.text('Submit for Approval'));

      expect(
        find.textContaining('We could not send your details'),
        findsOneWidget,
      );
      expect(find.text('Tell us about your business'), findsOneWidget);
      expect(backend.users.submissions, isEmpty);
    });
  });

  group('Pending approval', () {
    testWidgets('a wholesaler under review sees no catalogue, prices, or '
        'location screen', (tester) async {
      final backend = wholesalerBackend(
        status: WholesaleApprovalStatus.pending,
        addresses: [savedAddress()],
      );
      await pumpApp(tester, backend);

      expect(find.text('Your account is under review'), findsOneWidget);
      expect(find.textContaining('usually within 24 hours'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(backend.prices.requests, isEmpty);
      // Registered already, so the approval can reach them as a notification.
      expect(backend.push.registered, ['uid-1']);
      expect(backend.serviceability.checked, isEmpty);
    });

    testWidgets('moves on by itself the moment the admin approves', (
      tester,
    ) async {
      final backend = wholesalerBackend(
        status: WholesaleApprovalStatus.pending,
      );
      await pumpApp(tester, backend);
      expect(find.text('Your account is under review'), findsOneWidget);

      backend.users.put(
        backend.users.users['uid-1']!.copyWith(
          wholesaleApprovalStatus: WholesaleApprovalStatus.approved,
        ),
      );
      await settle(tester);

      expect(find.text('Set your location'), findsOneWidget);
    });

    testWidgets('a rejection shows the admin\'s reason and lets the '
        'wholesaler send the details again', (tester) async {
      final backend = wholesalerBackend(
        status: WholesaleApprovalStatus.rejected,
        rejectionReason: 'Licence photo is unreadable',
      );
      await pumpApp(tester, backend);

      expect(find.text('We could not approve your account'), findsOneWidget);
      expect(find.text('Licence photo is unreadable'), findsOneWidget);

      await tapVisible(tester, find.text('Update and resubmit'));
      expect(find.text('Tell us about your business'), findsOneWidget);
      // What was sent before is filled in, and the old document is kept
      // unless a new one is chosen.
      expect(find.text('Sharma Kirana Store'), findsOneWidget);
      expect(find.textContaining('Document on file'), findsOneWidget);

      await tapVisible(tester, find.text('Submit for Approval'));

      expect(backend.users.submissions.single.resubmitting, isTrue);
      expect(backend.storage.uploads, isEmpty);
      expect(
        backend.users.users['uid-1']!.wholesaleApprovalStatus,
        WholesaleApprovalStatus.pending,
      );
      expect(find.text('Your account is under review'), findsOneWidget);
    });

    testWidgets('being rejected while waiting updates the screen', (
      tester,
    ) async {
      final backend = wholesalerBackend(
        status: WholesaleApprovalStatus.pending,
      );
      await pumpApp(tester, backend);

      final current = backend.users.users['uid-1']!;
      backend.users.put(
        UserModel.fromMap('uid-1', {
          ...current.toMap(),
          'wholesaleApprovalStatus': 'rejected',
          'wholesaleReview': {'reason': 'GST certificate has expired'},
        }),
      );
      await settle(tester);

      expect(find.text('We could not approve your account'), findsOneWidget);
      expect(find.text('GST certificate has expired'), findsOneWidget);
    });

    testWidgets('offers Contact Support only when a number is set', (
      tester,
    ) async {
      final without = wholesalerBackend(
        status: WholesaleApprovalStatus.pending,
      );
      await pumpApp(tester, without);
      expect(find.text('Contact Support'), findsNothing);
    });

    testWidgets('Contact Support dials the support number', (tester) async {
      final backend = wholesalerBackend(status: WholesaleApprovalStatus.pending)
        ..settings.supportPhone = '+911412345678';
      await pumpApp(tester, backend);

      await tapVisible(tester, find.text('Contact Support'));

      expect(backend.dialled, ['+911412345678']);
    });

    testWidgets('can sign out while waiting', (tester) async {
      await pumpApp(
        tester,
        wholesalerBackend(status: WholesaleApprovalStatus.pending),
      );

      await tapVisible(tester, find.text('Sign out'));

      expect(find.text('Welcome to Gurgalli Mart'), findsOneWidget);
    });
  });

  group('Account separation', () {
    testWidgets('a retail customer\'s number is turned away from the '
        'Wholesaler App', (tester) async {
      final backend = TestBackend.withCustomer(addresses: [savedAddress()])
        ..config = BuyerAppConfig.wholesaler;
      await pumpApp(tester, backend);

      expect(
        find.text('This number is a retail customer account'),
        findsOneWidget,
      );
      expect(find.byType(NavigationBar), findsNothing);
      expect(backend.prices.requests, isEmpty);
      // Nor does this phone start receiving the customer's order updates.
      expect(backend.push.registered, isEmpty);
      // The customer's account is left exactly as it was.
      expect(backend.users.users['uid-1']!.accountType, AccountType.customer);
      expect(backend.users.users['uid-1']!.wholesaleApprovalStatus, isNull);
    });
  });

  group('Wholesale shopping', () {
    TestBackend approved([List<CartItem> cart = const []]) {
      final backend = wholesalerBackend(addresses: [savedAddress()]);
      if (cart.isNotEmpty) {
        backend.carts.carts['uid-1'] = CartModel(userId: 'uid-1', items: cart);
      }
      return backend;
    }

    testWidgets('an approved wholesaler with an address goes straight to '
        'Home with wholesale prices', (tester) async {
      await pumpApp(tester, approved());

      expect(find.text('Shop by Category'), findsOneWidget);
      expect(_inCard('Whole Wheat Atta', find.text('₹200')), findsOneWidget);
      expect(
        _inCard('Whole Wheat Atta', find.text('Min. qty 12')),
        findsOneWidget,
      );
      // The retail price of the same product never appears.
      expect(find.text('₹212.50'), findsNothing);
    });

    testWidgets('ADD on a card puts the minimum order in the cart', (
      tester,
    ) async {
      final backend = approved();
      await pumpApp(tester, backend);

      await tapVisible(tester, _inCard('Whole Wheat Atta', find.text('ADD')));

      expect(backend.carts.carts['uid-1']!.quantityOf('atta-5kg'), 12);
    });

    testWidgets('the product page shows a per-unit price and the minimum '
        'order, and takes a typed quantity', (tester) async {
      final backend = approved();
      await pumpApp(tester, backend);
      await tapVisible(tester, _inCard('Whole Wheat Atta', find.text('5 kg')));

      expect(find.text('Per unit, inclusive of all taxes'), findsOneWidget);
      expect(find.text('Minimum order: 12 units'), findsOneWidget);
      expect(find.text('Enter quantity (min. 12)'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '5');
      await tapVisible(tester, find.text('Add to Cart'));
      expect(find.text('The minimum order is 12'), findsOneWidget);
      expect(backend.carts.carts, isEmpty);

      await tester.enterText(find.byType(TextField), '60');
      await tapVisible(tester, find.text('Add to Cart'));
      expect(find.text('Only 50 in stock'), findsOneWidget);
      expect(backend.carts.carts, isEmpty);

      await tester.enterText(find.byType(TextField), '24');
      await tapVisible(tester, find.text('Add to Cart'));
      expect(backend.carts.carts['uid-1']!.quantityOf('atta-5kg'), 24);
      expect(find.text('24 in cart • ₹4,800'), findsOneWidget);
      expect(find.text('Update Cart'), findsOneWidget);
    });

    testWidgets('a product with no minimum can be ordered from one unit', (
      tester,
    ) async {
      final backend = approved();
      await pumpApp(tester, backend);
      await tapVisible(tester, _navTab('Categories'));
      await tapVisible(tester, _inCard('Maida', find.text('1 kg')));

      expect(find.textContaining('Minimum order'), findsNothing);
      expect(find.text('Enter quantity'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '1');
      await tapVisible(tester, find.text('Add to Cart'));

      expect(backend.carts.carts['uid-1']!.quantityOf('maida-1kg'), 1);
    });

    testWidgets('a cart line below the minimum blocks checkout', (
      tester,
    ) async {
      await pumpApp(
        tester,
        approved(const [CartItem(productId: 'atta-5kg', qty: 5)]),
      );
      await tapVisible(tester, _navTab('Cart'));

      expect(find.text('Minimum order is 12'), findsOneWidget);
      await tapVisible(tester, find.text('Proceed to Checkout'));
      expect(find.text('How do you want it?'), findsNothing);
    });

    testWidgets('stepping down from the minimum removes the line rather '
        'than going below it', (tester) async {
      final backend = approved(const [
        CartItem(productId: 'atta-5kg', qty: 13),
      ]);
      await pumpApp(tester, backend);
      await tapVisible(tester, _navTab('Cart'));

      await tapVisible(tester, find.byTooltip('Decrease quantity'));
      expect(backend.carts.carts['uid-1']!.quantityOf('atta-5kg'), 12);

      await tapVisible(tester, find.byTooltip('Remove from cart'));
      expect(backend.carts.carts['uid-1']!.isEmpty, isTrue);
    });

    testWidgets('a bulk order is placed at wholesale prices', (tester) async {
      final backend = approved(const [
        CartItem(productId: 'atta-5kg', qty: 12),
      ]);
      await pumpApp(tester, backend);
      await tapVisible(tester, _navTab('Cart'));
      expect(find.text('₹2,400'), findsNWidgets(2)); // line and item total

      await tapVisible(tester, find.text('Proceed to Checkout'));
      await tapVisible(tester, find.text('Continue to Checkout'));
      await tapVisible(tester, find.text('Place Order · ₹2,420'));

      final sent = backend.orders.placed.single;
      expect(
        [for (final item in sent.items) item.toMap()],
        [
          {'productId': 'atta-5kg', 'qty': 12},
        ],
      );
      expect(find.text('Order confirmed'), findsOneWidget);
      expect(find.text('Keep ₹2,420 ready to pay in cash'), findsOneWidget);
    });

    testWidgets('the account screen leads with the business and its '
        'approval', (tester) async {
      await pumpApp(tester, approved());
      await tapVisible(tester, _navTab('Account'));

      expect(find.text('Sharma Kirana Store'), findsOneWidget);
      expect(find.text('Approval Status'), findsOneWidget);
      expect(find.text('Approved'), findsOneWidget);
      expect(find.text('GSTIN 08ABCDE1234F1Z5'), findsOneWidget);
      expect(find.text('Business Account'), findsOneWidget);
      expect(find.text('12 Shanti Path, Jaipur'), findsOneWidget);
    });
  });
}
