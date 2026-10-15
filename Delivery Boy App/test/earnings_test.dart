import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';
import 'package:gurgalli_delivery/src/deliveries/delivery_summary.dart';

import 'fakes.dart';

TestDelivery _delivered(String id, DateTime at, {double earning = 35}) =>
    TestDelivery(
      id: id,
      orderId: 'order-$id',
      status: DeliveryStatus.delivered,
      earning: earning,
      dropAddress: 'Address of $id',
      deliveredAt: at,
    );

/// A partner with three deliveries today, one earlier this week, and one
/// from last month.
TestBackend _withHistory() => TestBackend()
  ..partnerDoc!.addAll({'balance': 500, 'cashInHand': 910, 'deliveredCount': 5})
  ..deliveries.addAll([
    _delivered('today1', testNow.subtract(const Duration(hours: 1))),
    _delivered(
      'today2',
      testNow.subtract(const Duration(hours: 3)),
      earning: 32,
    ),
    _delivered('today3', DateTime(2026, 10, 7, 0, 5), earning: 45),
    _delivered('monday', DateTime(2026, 10, 5, 18)),
    _delivered('old', DateTime(2026, 9, 1, 10)),
    TestDelivery(id: 'declined', status: DeliveryStatus.rejected),
  ]);

void main() {
  group('delivery summaries', () {
    final all = [
      for (final delivery in _withHistory().deliveries) delivery.toModel(),
    ];

    test('today is the calendar day, newest first', () {
      final today = deliveredToday(all, testNow);

      expect(today.map((delivery) => delivery.id), [
        'today1',
        'today2',
        'today3',
      ]);
      expect(totalEarning(today), 112);
    });

    test('this week is the last seven days, and only completed deliveries', () {
      final week = deliveredThisWeek(all, testNow);

      expect(week.map((delivery) => delivery.id), [
        'today1',
        'today2',
        'today3',
        'monday',
      ]);
      expect(totalEarning(week), 147);
    });

    test('formats distances and order references', () {
      expect(formatDistance(0.85), '850 m');
      expect(formatDistance(2.14), '2.1 km');
      expect(orderReference('8fKq2LmZx91orfxok'), '#ORFXOK');
      expect(orderReference('ab12'), '#AB12');
    });
  });

  group('My Deliveries', () {
    testWidgets('lists today\'s deliveries and what each paid', (tester) async {
      await pumpApp(tester, _withHistory());

      expect(find.text('3 deliveries'), findsOneWidget);
      expect(find.text('₹112'), findsOneWidget);

      await tapVisible(tester, find.text('Orders'));

      expect(find.text('Today (3)'), findsOneWidget);
      expect(find.text('This Week (4)'), findsOneWidget);
      expect(find.text('Earned ₹112'), findsOneWidget);
      expect(find.text('#TODAY1 • Address of today1'), findsOneWidget);
      expect(find.text('₹45'), findsOneWidget);
      expect(find.textContaining('MONDAY'), findsNothing);
    });

    testWidgets('switches to the week', (tester) async {
      await pumpApp(tester, _withHistory());
      await tapVisible(tester, find.text('Orders'));

      await tapVisible(tester, find.text('This Week (4)'));

      expect(find.text('Earned ₹147'), findsOneWidget);
      expect(find.textContaining('#MONDAY'), findsOneWidget);
      expect(find.textContaining('#-OLD'), findsNothing);
    });

    testWidgets('says so when there is nothing yet', (tester) async {
      await pumpApp(tester, TestBackend());
      await tapVisible(tester, find.text('Orders'));

      expect(find.text('No deliveries yet today.'), findsOneWidget);
    });
  });

  group('My Earnings', () {
    Future<void> openEarnings(WidgetTester tester, TestBackend backend) async {
      await pumpApp(tester, backend);
      await tapVisible(tester, find.text('Earnings'));
    }

    testWidgets('shows the balance, the cash to hand in, and the bank', (
      tester,
    ) async {
      await openEarnings(tester, _withHistory());

      expect(find.text('Available balance'), findsOneWidget);
      expect(find.text('₹500'), findsOneWidget);
      expect(find.text('Cash to hand in at the store'), findsOneWidget);
      expect(find.text('₹910'), findsOneWidget);
      expect(find.text('••••••••9012 • SBIN0001234'), findsOneWidget);
      expect(find.text('Default'), findsOneWidget);
    });

    testWidgets('requests a withdrawal and takes it off the balance', (
      tester,
    ) async {
      final backend = _withHistory();
      await openEarnings(tester, backend);

      await tester.enterText(find.byType(TextField), '300');
      await tapVisible(tester, find.text('Withdraw Now'));

      expect(backend.calls, ['withdraw:300']);
      expect(find.text('₹200'), findsOneWidget);
      expect(
        find.textContaining('Withdrawal of ₹300 requested'),
        findsOneWidget,
      );
      expect(find.text('Recent withdrawals'), findsOneWidget);
      expect(find.text('Processing'), findsOneWidget);
    });

    testWidgets('refuses more than the balance without asking the backend', (
      tester,
    ) async {
      final backend = _withHistory();
      await openEarnings(tester, backend);

      await tester.enterText(find.byType(TextField), '501');
      await tapVisible(tester, find.text('Withdraw Now'));

      expect(
        find.text('That is more than your available balance.'),
        findsOneWidget,
      );
      expect(backend.calls, isEmpty);

      await tester.enterText(find.byType(TextField), '');
      await tapVisible(tester, find.text('Withdraw Now'));
      expect(find.text('Enter an amount in whole rupees.'), findsOneWidget);
      expect(backend.calls, isEmpty);
    });

    testWidgets('shows the backend\'s reason when it refuses', (tester) async {
      final backend = _withHistory()
        ..nextError = Refused('That is more than your available balance.');
      await openEarnings(tester, backend);

      await tester.enterText(find.byType(TextField), '100');
      await tapVisible(tester, find.text('Withdraw Now'));

      expect(
        find.text('That is more than your available balance.'),
        findsOneWidget,
      );
      expect(find.text('₹500'), findsOneWidget);
    });

    testWidgets('has nothing to withdraw at zero', (tester) async {
      await openEarnings(tester, TestBackend());

      expect(find.text('₹0'), findsOneWidget);
      expect(find.text('Cash to hand in at the store'), findsNothing);
      final button = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Withdraw Now'),
      );
      expect(button.onPressed, isNull);
    });
  });

  group('Account', () {
    Future<void> openAccount(WidgetTester tester, TestBackend backend) async {
      await pumpApp(tester, backend);
      await tapVisible(tester, find.text('Account'));
    }

    testWidgets('shows the partner\'s approved details', (tester) async {
      await openAccount(tester, _withHistory());

      expect(find.text('Approved'), findsOneWidget);
      expect(find.text('Motorbike • RJ14 AB 1234'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      expect(find.text('Call support'), findsNothing);
    });

    testWidgets('calls the emergency number and support', (tester) async {
      final backend = _withHistory()..supportPhone = '+911412345678';
      await openAccount(tester, backend);

      await tapVisible(tester, find.text('Emergency SOS'));
      await tapVisible(tester, find.text('Call support'));

      expect(backend.opened, [
        Uri(scheme: 'tel', path: '112'),
        Uri(scheme: 'tel', path: '+911412345678'),
      ]);
    });

    testWidgets('signing out goes off duty first', (tester) async {
      final backend = _withHistory()..partnerDoc!['isOnline'] = true;
      await openAccount(tester, backend);

      await tapVisible(tester, find.text('Sign out'));

      expect(backend.calls, ['goOffline']);
      expect(backend.auth.signedOut, isTrue);
      expect(find.text('Continue'), findsOneWidget);
    });
  });
}
