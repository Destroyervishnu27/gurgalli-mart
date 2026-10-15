import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import 'fakes.dart';

// The Admin Mobile app is this panel on a phone. These run the jobs an admin
// does on the move at a phone's size, where a layout that only fits a
// browser window would overflow and fail the test.

const _phone = Size(390, 800);

/// Opens a section from the drawer.
Future<void> _open(WidgetTester tester, String label) async {
  await tapVisible(tester, find.byTooltip('Open navigation menu'));
  await tapVisible(tester, find.widgetWithText(ListTile, label));
}

void main() {
  testWidgets('the dashboard shows the live orders', (tester) async {
    final backend = TestBackend()
      ..addOrder(id: 'order-aaa111')
      ..addOrder(
        id: 'order-bbb222',
        userId: 'sharma',
        type: AccountType.wholesaler,
        status: OrderStatus.packed,
        total: 6740,
      );
    await pumpApp(tester, backend, size: _phone);

    expect(find.text('Orders today'), findsOneWidget);
    expect(find.text('Live Orders'), findsOneWidget);
    expect(find.text('#AAA111'), findsOneWidget);
    expect(find.text('#BBB222'), findsOneWidget);
  });

  testWidgets('packs an order and assigns a partner', (tester) async {
    final backend = TestBackend()..addOrder(id: 'order-new111');
    await pumpApp(tester, backend, size: _phone);

    await tapVisible(tester, find.text('#NEW111'));
    await tapVisible(tester, find.text('Mark Packed'));
    await tapVisible(tester, find.text('Assign Partner'));
    await tapVisible(tester, find.text('On duty'));

    expect(backend.calls, [
      'markPacked:order-new111',
      'assign:order-new111:ravi',
    ]);
    expect(find.text('Reassign Partner'), findsOneWidget);
  });

  testWidgets('cancels an order with a reason', (tester) async {
    final backend = TestBackend()..addOrder(id: 'order-new111');
    await pumpApp(tester, backend, size: _phone);
    await _open(tester, 'Orders');

    await tapVisible(tester, find.text('#NEW111'));
    await tapVisible(tester, find.text('Cancel Order'));
    await tester.enterText(find.byType(TextField).last, 'Out of stock');
    await settle(tester);
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Cancel order'));

    expect(backend.calls, ['cancel:order-new111:Out of stock']);
  });

  testWidgets('approves a delivery partner', (tester) async {
    final backend = TestBackend();
    await pumpApp(tester, backend, size: _phone);
    await _open(tester, 'Delivery Partners');

    await tapVisible(tester, find.text('Meena'));
    expect(find.text('Identity Proof'), findsOneWidget);
    await tapVisible(tester, find.text('Approve'));

    expect(backend.calls, ['reviewPartner:meena:true:']);
  });

  testWidgets('approves a wholesaler', (tester) async {
    final backend = TestBackend();
    await pumpApp(tester, backend, size: _phone);
    await _open(tester, 'Users');

    await tapVisible(
      tester,
      find.widgetWithText(ChoiceChip, 'Pending Approval'),
    );
    await tapVisible(tester, find.text('R. Sharma'));
    expect(find.text('Business Document'), findsOneWidget);
    await tapVisible(tester, find.text('Approve'));

    expect(backend.calls, ['reviewWholesaler:sharma:true:']);
  });

  testWidgets('every other section opens without overflowing', (tester) async {
    await pumpApp(tester, TestBackend(), size: _phone);

    for (final (section, landmark) in const [
      ('Catalogue', 'Add Product'),
      ('Categories', 'Add Category'),
      ('Inventory', 'Low or out of stock only'),
      ('Delivery Zones', 'Save Zone'),
      ('Promotions', 'Add Coupon'),
      ('Analytics', 'Best Sellers'),
      ('Settings', 'Save Settings'),
    ]) {
      await _open(tester, section);
      expect(find.text(landmark), findsWidgets, reason: section);
    }
  });

  testWidgets('the product form fits a phone', (tester) async {
    final backend = TestBackend();
    await pumpApp(tester, backend, size: _phone);
    await _open(tester, 'Catalogue');

    await tapVisible(tester, find.text('Whole Wheat Atta (5 kg)'));
    expect(find.text('Edit Product'), findsOneWidget);
    // The form is longer than the screen: scroll to the price, then back up
    // to the Save button.
    final page = find.byType(ListView).first;
    await tester.dragUntilVisible(
      field('Wholesale Price (₹)'),
      page,
      const Offset(0, -300),
    );
    await settle(tester);
    await tester.enterText(field('Wholesale Price (₹)'), '175');
    await tester.dragUntilVisible(
      find.text('Save Product'),
      page,
      const Offset(0, 300),
    );
    await tapVisible(tester, find.text('Save Product'));

    expect(backend.calls, ['saveProduct:atta']);
    expect(backend.pricing['atta']!.wholesalePrice, 175);
  });
}
