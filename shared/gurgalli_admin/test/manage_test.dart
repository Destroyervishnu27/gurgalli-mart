import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_admin/src/features/analytics/analytics_screen.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import 'fakes.dart';

Future<void> _typeReason(WidgetTester tester, String reason) async {
  await tester.enterText(find.byType(TextField).last, reason);
  await settle(tester);
}

void main() {
  group('categories', () {
    testWidgets('adds a category and a sub-category under it', (tester) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);
      await openSection(tester, 'Categories');

      await tapVisible(tester, find.text('Add Category'));
      await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Bakery');
      await tapVisible(tester, find.text('Save'));
      await tapVisible(tester, find.text('Bakery'));
      await tapVisible(tester, find.text('Add Sub-category'));
      await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Bread');
      await tapVisible(tester, find.text('Save'));

      expect(backend.calls, [
        'addCategory:Bakery:',
        'addCategory:Bread:bakery',
      ]);
      expect(find.text('Sub-categories of Bakery'), findsOneWidget);
      expect(find.text('Bread'), findsOneWidget);
    });

    testWidgets('shows the sub-categories of the chosen category', (
      tester,
    ) async {
      await pumpApp(tester, TestBackend());
      await openSection(tester, 'Categories');

      expect(find.text('Atta & Flour'), findsNothing);
      await tapVisible(tester, find.text('Grocery & Staples'));

      expect(find.text('Atta & Flour'), findsOneWidget);
      expect(find.text('2 products'), findsOneWidget);
    });

    testWidgets('will not delete a category that is still in use', (
      tester,
    ) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);
      await openSection(tester, 'Categories');

      await tapVisible(tester, find.byTooltip('Delete Grocery & Staples'));
      expect(find.textContaining('still has 1 sub-category'), findsOneWidget);

      await tapVisible(tester, find.byTooltip('Delete Dairy'));
      expect(find.textContaining('still has 1 product'), findsOneWidget);
      expect(backend.calls, isEmpty);

      await tapVisible(tester, find.byTooltip('Delete Snacks'));
      await tapVisible(tester, find.widgetWithText(FilledButton, 'Delete'));
      expect(backend.calls, ['deleteCategory:empty']);
    });

    testWidgets('renames a category', (tester) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);
      await openSection(tester, 'Categories');

      await tapVisible(tester, find.byTooltip('Rename Dairy'));
      await tester.enterText(
        find.widgetWithText(TextField, 'Name'),
        'Dairy & Eggs',
      );
      await tapVisible(tester, find.text('Save'));

      expect(backend.calls, ['renameCategory:dairy:Dairy & Eggs']);
      expect(find.text('Dairy & Eggs'), findsOneWidget);
    });
  });

  group('inventory', () {
    testWidgets('flags what is low and what is out', (tester) async {
      await pumpApp(tester, TestBackend());
      await openSection(tester, 'Inventory');

      expect(find.text('In stock'), findsOneWidget);
      expect(find.text('Low'), findsOneWidget);
      expect(find.text('Out of stock'), findsOneWidget);

      await tapVisible(tester, find.text('Low or out of stock only'));

      expect(find.text('Whole Wheat Atta (5 kg)'), findsNothing);
      expect(find.text('Toned Milk (500 ml)'), findsOneWidget);
      expect(find.text('Salt'), findsOneWidget);
    });

    testWidgets('updates stock and the reorder level', (tester) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);
      await openSection(tester, 'Inventory');

      await tapVisible(tester, find.text('Update').at(1));
      await tester.enterText(find.widgetWithText(TextField, 'Stock'), '48');
      await tester.enterText(
        find.widgetWithText(TextField, 'Reorder Level'),
        '12',
      );
      await tapVisible(tester, find.text('Save'));

      expect(backend.calls, ['setStock:milk:48:12']);
      expect(find.text('Stock updated for Toned Milk.'), findsOneWidget);
      expect(find.text('Low'), findsNothing);
    });
  });

  group('delivery zones', () {
    testWidgets('lists the zones with their centre and radius', (tester) async {
      await pumpApp(tester, TestBackend());
      await openSection(tester, 'Delivery Zones');

      expect(find.text('map of 1 zones'), findsOneWidget);
      expect(find.text('Mahesh Nagar Zone'), findsOneWidget);
      expect(find.text('26.8801, 75.7851'), findsOneWidget);
      expect(find.text('5 km'), findsOneWidget);
      expect(find.text('Active'), findsWidgets);
    });

    testWidgets('creates a zone by tapping the map and setting a radius', (
      tester,
    ) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);
      await openSection(tester, 'Delivery Zones');

      await tester.enterText(field('Zone Name'), 'C-Scheme Zone');
      await tester.enterText(field('Store'), 'C-Scheme DS');
      await tapVisible(tester, find.text('map of 1 zones'));
      await tester.enterText(field('Radius (km)'), '2.5');
      await settle(tester);
      // The zone being drawn appears on the map before it is saved.
      expect(find.text('map of 1 zones, drawing 2.5 km'), findsOneWidget);

      await tapVisible(tester, find.text('Save Zone'));

      final saved = zoneRepository.lastSaved!;
      expect(saved.id, isEmpty);
      expect(saved.name, 'C-Scheme Zone');
      expect(saved.centerLat, 26.9);
      expect(saved.centerLng, 75.8);
      expect(saved.radiusKm, 2.5);
      expect(saved.active, isTrue);
      expect(find.text('map of 2 zones'), findsOneWidget);
      expect(find.text('C-Scheme Zone saved.'), findsOneWidget);
    });

    testWidgets('edits a zone, and can switch it off', (tester) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);
      await openSection(tester, 'Delivery Zones');

      await tapVisible(tester, find.text('Edit'));
      expect(find.text('Edit Zone'), findsOneWidget);
      await tester.enterText(field('Radius (km)'), '3');
      await tapVisible(tester, find.byType(Switch));
      await tapVisible(tester, find.text('Save Zone'));

      final saved = zoneRepository.lastSaved!;
      expect(saved.id, 'mahesh-nagar');
      expect(saved.radiusKm, 3);
      expect(saved.active, isFalse);
      expect(saved.storeAddress, '92, 80 Feet Rd');
      expect(find.text('Inactive'), findsOneWidget);
    });

    testWidgets('needs a place and a sensible radius', (tester) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);
      await openSection(tester, 'Delivery Zones');

      await tester.enterText(field('Zone Name'), 'Nowhere');
      await tester.enterText(field('Store'), 'None');
      await tester.enterText(field('Radius (km)'), '80');
      await tapVisible(tester, find.text('Save Zone'));

      expect(find.text('Tap the map, or enter it'), findsNWidgets(2));
      expect(find.text('At most 50 km'), findsOneWidget);
      expect(backend.calls, isEmpty);
    });
  });

  group('delivery partners', () {
    testWidgets('approves a partner who has sent their documents', (
      tester,
    ) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);
      await openSection(tester, 'Delivery Partners');

      expect(find.text('Waiting for review'), findsOneWidget);
      await tapVisible(tester, find.text('Meena'));
      expect(find.text('987654321098'), findsOneWidget);
      await tapVisible(tester, find.text('Identity Proof'));
      await tapVisible(tester, find.text('Approve'));

      expect(backend.opened, [Uri.parse('https://storage.test/meena-id.jpg')]);
      expect(backend.calls, ['reviewPartner:meena:true:']);
      expect(find.text('Meena is approved.'), findsOneWidget);
    });

    testWidgets('rejects with a reason the partner will see', (tester) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);
      await openSection(tester, 'Delivery Partners');

      await tapVisible(tester, find.text('Meena'));
      await tapVisible(tester, find.text('Reject'));
      await _typeReason(tester, 'The ID photo is blurred');
      await tapVisible(tester, find.widgetWithText(FilledButton, 'Reject'));

      expect(backend.calls, [
        'reviewPartner:meena:false:The ID photo is blurred',
      ]);
    });

    testWidgets('records cash handed in', (tester) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);
      await openSection(tester, 'Delivery Partners');

      expect(find.text('₹459.50'), findsOneWidget);
      await tapVisible(tester, find.text('Ravi Kumar'));
      await tapVisible(tester, find.text('Cash Received'));
      await tapVisible(
        tester,
        find.widgetWithText(FilledButton, 'Cash Received'),
      );

      expect(backend.calls, ['settleCash:ravi']);
    });

    testWidgets('marks a payout request paid', (tester) async {
      final backend = TestBackend()
        ..withdrawals.add(
          WithdrawalModel(
            id: 'w1',
            partnerId: 'ravi',
            amount: 50,
            createdAt: testNow,
          ),
        );
      await pumpApp(tester, backend);
      await openSection(tester, 'Delivery Partners');

      expect(find.text('To pay'), findsOneWidget);
      await tapVisible(tester, find.text('Mark Paid'));
      expect(find.textContaining('does not move any money'), findsOneWidget);
      await tapVisible(tester, find.widgetWithText(FilledButton, 'Mark Paid'));

      expect(backend.calls, ['settleWithdrawal:w1:true']);
      expect(find.text('Paid'), findsOneWidget);
    });
  });

  group('users', () {
    testWidgets('filters to the wholesalers waiting for approval', (
      tester,
    ) async {
      await pumpApp(tester, TestBackend());
      await openSection(tester, 'Users');

      expect(find.text('Asha'), findsOneWidget);
      await tapVisible(
        tester,
        find.widgetWithText(ChoiceChip, 'Pending Approval'),
      );

      // Gupta has not sent any details, so there is nothing to approve yet.
      expect(find.text('R. Sharma'), findsOneWidget);
      expect(find.text('Gupta'), findsNothing);
      expect(find.text('Asha'), findsNothing);
    });

    testWidgets('approves a wholesaler after looking at their document', (
      tester,
    ) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);
      await openSection(tester, 'Users');

      await tapVisible(tester, find.text('R. Sharma'));
      expect(find.text('08ABCDE1234F1Z5'), findsOneWidget);
      await tapVisible(tester, find.text('Business Document'));
      await tapVisible(tester, find.text('Approve'));

      expect(backend.opened, [Uri.parse('https://storage.test/sharma.pdf')]);
      expect(backend.calls, ['reviewWholesaler:sharma:true:']);
      expect(
        find.text('Sharma Kirana can now see wholesale prices.'),
        findsOneWidget,
      );
      expect(find.text('Approved wholesaler'), findsWidgets);
    });

    testWidgets('rejects a wholesaler with a reason', (tester) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);
      await openSection(tester, 'Users');

      await tapVisible(tester, find.text('R. Sharma'));
      await tapVisible(tester, find.text('Reject'));
      await _typeReason(tester, 'GSTIN does not match');
      await tapVisible(tester, find.widgetWithText(FilledButton, 'Reject'));

      expect(backend.calls, [
        'reviewWholesaler:sharma:false:GSTIN does not match',
      ]);
    });

    testWidgets('offers no decision before the details are in', (tester) async {
      await pumpApp(tester, TestBackend());
      await openSection(tester, 'Users');

      await tapVisible(tester, find.text('Gupta'));

      expect(
        find.textContaining('has not sent their business details'),
        findsOneWidget,
      );
      expect(find.text('Approve'), findsNothing);
    });
  });

  group('promotions', () {
    testWidgets('lists coupons with how often they were used', (tester) async {
      await pumpApp(tester, TestBackend());
      await openSection(tester, 'Promotions');

      expect(find.text('WELCOME50'), findsOneWidget);
      expect(find.text('₹50 off'), findsOneWidget);
      expect(find.text('₹300'), findsOneWidget);
      expect(find.text('Live'), findsOneWidget);
    });

    testWidgets('adds a coupon, with its code in capitals', (tester) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);
      await openSection(tester, 'Promotions');

      await tapVisible(tester, find.text('Add Coupon'));
      await tester.enterText(field('Code'), 'diwali10');
      await tester.enterText(field('Discount Value'), '100');
      await tester.enterText(field('Minimum Order (₹)'), '500');
      await tapVisible(tester, find.text('Save Coupon'));

      final saved = couponRepository.lastSaved!;
      expect(saved.code, 'DIWALI10');
      expect(saved.type, DiscountType.fixed);
      expect(saved.value, 100);
      expect(saved.minOrderValue, 500);
      expect(saved.usageLimit, isNull);
      expect(find.text('Coupon DIWALI10 saved.'), findsOneWidget);
    });

    testWidgets('will not reuse a code', (tester) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);
      await openSection(tester, 'Promotions');

      await tapVisible(tester, find.text('Add Coupon'));
      await tester.enterText(field('Code'), 'welcome50');
      await tester.enterText(field('Discount Value'), '10');
      await tapVisible(tester, find.text('Save Coupon'));

      expect(
        find.text('Another coupon already uses the code WELCOME50.'),
        findsOneWidget,
      );
      expect(backend.calls, isEmpty);
    });

    testWidgets('edits a coupon without losing its use count', (tester) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);
      await openSection(tester, 'Promotions');

      await tapVisible(tester, find.text('Edit'));
      await tapVisible(tester, find.byType(Switch));
      await tapVisible(tester, find.text('Save Coupon'));

      final saved = couponRepository.lastSaved!;
      expect(saved.id, 'c1');
      expect(saved.active, isFalse);
      expect(saved.usedCount, 3);
      expect(find.text('Off'), findsOneWidget);
    });
  });

  group('analytics', () {
    OrderModel order(
      String id, {
      AccountType type = AccountType.customer,
      OrderStatus status = OrderStatus.delivered,
      double total = 100,
      int daysAgo = 0,
      String item = 'Atta',
      int qty = 1,
    }) => OrderModel(
      id: id,
      userId: 'u',
      accountTypeAtOrder: type,
      status: status,
      items: [
        OrderItem(productId: item, name: item, qty: qty, mrp: 1, unitPrice: 1),
      ],
      totals: OrderTotals(itemTotal: total, grandTotal: total),
      createdAt: testNow.subtract(Duration(days: daysAgo)),
    );

    test('splits sales into retail and wholesale', () {
      final report = SalesReport([
        order('a', total: 200),
        order('b', total: 300, item: 'Milk', qty: 4),
        order('c', type: AccountType.wholesaler, total: 6000, qty: 12),
        order('d', status: OrderStatus.cancelled, total: 999),
        order('e', status: OrderStatus.refunded, total: 999),
        order('f', status: OrderStatus.placed, total: 999),
        order('g', total: 999, daysAgo: 9),
      ], since: testNow.subtract(const Duration(days: 7)));

      expect(report.retail.orders, 2);
      expect(report.retail.revenue, 500);
      expect(report.retail.averageOrder, 250);
      expect(report.wholesale.orders, 1);
      expect(report.wholesale.revenue, 6000);
      expect(report.revenue, 6500);
      expect(report.cancelled, 2);
      expect(report.topProducts.first.key, 'Atta');
      expect(report.topProducts.first.value, 13);
      expect(report.topProducts.last.value, 4);
    });

    test('an empty period has no average to divide by', () {
      final report = SalesReport(const [], since: testNow);

      expect(report.revenue, 0);
      expect(report.retail.averageOrder, 0);
      expect(report.topProducts, isEmpty);
    });

    testWidgets('shows the split and the best sellers', (tester) async {
      final backend = TestBackend()
        ..addOrder(id: 'o1', total: 500)
        ..addOrder(
          id: 'o2',
          type: AccountType.wholesaler,
          total: 1500,
          createdAt: testNow.subtract(const Duration(days: 3)),
        );
      await pumpApp(tester, backend);
      await openSection(tester, 'Analytics');

      expect(find.text('₹2,000 from 2 orders'), findsOneWidget);
      expect(find.text('₹500 • 25%'), findsOneWidget);
      expect(find.text('₹1,500 • 75%'), findsOneWidget);
      expect(find.text('2 sold'), findsOneWidget);

      await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Today'));
      expect(find.text('₹500 from 1 order'), findsOneWidget);
    });
  });

  group('settings', () {
    testWidgets('saves fees, slot hours, partner pay, and the support number', (
      tester,
    ) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);
      await openSection(tester, 'Settings');

      expect(
        tester
            .widget<TextFormField>(field('Delivery Fee (₹)'))
            .controller!
            .text,
        '20',
      );
      await tester.enterText(field('Delivery Fee (₹)'), '30');
      await tester.enterText(field('Per Delivery (₹)'), '40');
      await tester.enterText(field('Support Phone'), '+91 141 2345678');
      await tapVisible(tester, find.text('Save Settings'));

      expect(backend.calls, [
        'saveCheckout',
        'savePartnerPay',
        'saveSupportPhone',
      ]);
      expect(backend.checkout.deliveryFee, 30);
      expect(backend.checkout.slotStartHour, 8);
      expect(backend.partnerPay, (basePay: 40.0, perKmPay: 5.0));
      expect(backend.supportPhone, '+91 141 2345678');
      expect(find.text('Settings saved.'), findsOneWidget);
    });

    testWidgets('refuses slot hours that do not fit in a day', (tester) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);
      await openSection(tester, 'Settings');

      await tester.enterText(field('First Slot Starts (hour)'), '22');
      await tester.enterText(field('Last Slot Ends (hour)'), '8');
      await tapVisible(tester, find.text('Save Settings'));

      expect(
        find.text('Hours run from 0 to 24, start before end'),
        findsOneWidget,
      );
      expect(backend.calls, isEmpty);
    });
  });

  group('on a phone', () {
    testWidgets('the menu is a drawer', (tester) async {
      await pumpApp(tester, TestBackend(), size: const Size(400, 850));

      expect(find.text('Live Orders'), findsOneWidget);
      expect(find.text('Catalogue'), findsNothing);

      await tapVisible(tester, find.byTooltip('Open navigation menu'));
      await tapVisible(tester, find.widgetWithText(ListTile, 'Inventory'));

      expect(find.text('Low or out of stock only'), findsOneWidget);
      // The drawer closed itself.
      expect(find.text('Catalogue'), findsNothing);
    });
  });
}
