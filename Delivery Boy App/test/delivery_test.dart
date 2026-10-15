import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';
import 'package:gurgalli_delivery/src/location/partner_location.dart';

import 'fakes.dart';

/// An approved partner who is on duty.
TestBackend _onDuty() => TestBackend()
  ..partnerDoc!.addAll({
    'isOnline': true,
    'currentLocation': const GeoPoint(26.881, 75.786),
  });

Future<void> _enterCode(WidgetTester tester, String code) async {
  await tapVisible(tester, find.text('Enter Delivery Code'));
  await tester.enterText(find.byType(TextField), code);
  await settle(tester);
}

void main() {
  group('duty', () {
    testWidgets('an approved partner starts on Duty Home, off duty', (
      tester,
    ) async {
      await pumpApp(tester, TestBackend());

      expect(find.text('Ravi Kumar'), findsOneWidget);
      expect(find.text('OFFLINE'), findsOneWidget);
      expect(find.text("Today's earnings"), findsOneWidget);
      expect(find.text('0 deliveries'), findsOneWidget);
      expect(find.text('Go on duty to receive orders'), findsOneWidget);
    });

    testWidgets('going on duty sends the partner\'s location', (tester) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);

      await tapVisible(tester, find.byType(Switch));

      expect(backend.calls, ['goOnline@26.881,75.786']);
      expect(find.text('ONLINE'), findsOneWidget);
      expect(find.text('You are on duty'), findsOneWidget);
      expect(find.text('map me@26.881,75.786'), findsOneWidget);
    });

    testWidgets('cannot go on duty without location access', (tester) async {
      final backend = TestBackend()
        ..locationError = const LocationException(
          LocationFailure.permissionDenied,
        );
      await pumpApp(tester, backend);

      await tapVisible(tester, find.byType(Switch));

      expect(find.text('Allow location access to go on duty.'), findsOneWidget);
      expect(backend.calls, isEmpty);
      expect(find.text('OFFLINE'), findsOneWidget);
    });

    testWidgets('shows the backend\'s reason when it refuses', (tester) async {
      final backend = TestBackend()
        ..nextError = Refused('Your documents have not been approved yet.');
      await pumpApp(tester, backend);

      await tapVisible(tester, find.byType(Switch));

      expect(
        find.text('Your documents have not been approved yet.'),
        findsOneWidget,
      );
      expect(find.text('OFFLINE'), findsOneWidget);
    });

    testWidgets('going off duty', (tester) async {
      final backend = _onDuty();
      await pumpApp(tester, backend);
      expect(find.text('ONLINE'), findsOneWidget);

      await tapVisible(tester, find.byType(Switch));

      expect(backend.calls, ['goOffline']);
      expect(find.text('OFFLINE'), findsOneWidget);
    });

    testWidgets('reports the partner\'s position only while on duty', (
      tester,
    ) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);
      expect(backend.positionListeners, 0);

      await tapVisible(tester, find.byType(Switch));
      expect(backend.positionListeners, 1);
      backend.positions.add(const GeoPoint(26.89, 75.79));
      await settle(tester);

      expect(backend.partnerLocations, [const GeoPoint(26.89, 75.79)]);
      expect(find.text('map me@26.89,75.79'), findsOneWidget);

      await tapVisible(tester, find.byType(Switch));
      expect(backend.positionListeners, 0);
    });
  });

  group('an order on offer', () {
    testWidgets('takes over the screen with what it pays and where it goes', (
      tester,
    ) async {
      final backend = _onDuty();
      await pumpApp(tester, backend);

      backend.offer();
      await settle(tester);

      expect(find.text('New delivery request'), findsOneWidget);
      expect(find.text('₹35 Earnings'), findsOneWidget);
      expect(find.text('Mahesh Nagar Store'), findsOneWidget);
      expect(find.text('12 Shanti Path, Jaipur, 302017'), findsOneWidget);
      expect(find.text('2.1 km • 3 items'), findsOneWidget);
      expect(find.text('Collect ₹455'), findsOneWidget);
      expect(find.text('Accept (01:00)'), findsOneWidget);
      expect(find.text('Duty Status'), findsNothing);
    });

    testWidgets('accepting opens the delivery, heading for the store', (
      tester,
    ) async {
      final backend = _onDuty();
      await pumpApp(tester, backend);
      backend.offer();
      await settle(tester);

      await tapVisible(tester, find.textContaining('Accept'));

      expect(backend.calls, ['accept:d1']);
      expect(find.text('Order #ABC123'), findsOneWidget);
      expect(find.text('Go to the store'), findsOneWidget);
      expect(find.text('Pickup checklist'), findsOneWidget);
    });

    testWidgets('rejecting returns to Duty Home', (tester) async {
      final backend = _onDuty();
      await pumpApp(tester, backend);
      backend.offer();
      await settle(tester);

      await tapVisible(tester, find.text('Reject'));

      expect(backend.calls, ['reject:d1']);
      expect(find.text('Duty Status'), findsOneWidget);
    });

    testWidgets('is rejected when the countdown runs out', (tester) async {
      final backend = _onDuty();
      await pumpApp(tester, backend);
      backend.offer();
      await settle(tester);

      for (var second = 0; second < 61; second++) {
        await tester.pump(const Duration(seconds: 1));
      }
      await settle(tester);

      expect(backend.calls, ['reject:d1']);
      expect(find.text('Duty Status'), findsOneWidget);
    });

    testWidgets('an offer opened late still leaves time to answer', (
      tester,
    ) async {
      final backend = _onDuty();
      backend.offer(createdAt: testNow.subtract(const Duration(minutes: 5)));
      await pumpApp(tester, backend);

      expect(find.text('Accept (00:15)'), findsOneWidget);
      expect(backend.calls, isEmpty);
    });

    testWidgets('stays open, with the reason, if accepting fails', (
      tester,
    ) async {
      final backend = _onDuty();
      await pumpApp(tester, backend);
      backend.offer();
      await settle(tester);
      backend.nextError = Refused('This order was cancelled.');

      await tapVisible(tester, find.textContaining('Accept'));

      expect(find.text('This order was cancelled.'), findsOneWidget);
      expect(find.text('New delivery request'), findsOneWidget);
    });
  });

  group('a delivery', () {
    TestBackend delivering(DeliveryStatus status) {
      final backend = _onDuty();
      backend.offer().status = status;
      return backend;
    }

    testWidgets('needs every item ticked off before it is picked up', (
      tester,
    ) async {
      final backend = delivering(DeliveryStatus.accepted);
      await pumpApp(tester, backend);
      await tapVisible(tester, find.textContaining('in progress'));

      expect(find.text('2 × Whole Wheat Atta'), findsOneWidget);
      await tapVisible(tester, find.text('Picked Up'));
      expect(backend.calls, isEmpty);

      await tapVisible(tester, find.text('2 × Whole Wheat Atta'));
      await tapVisible(tester, find.text('1 × Toned Milk'));
      await tapVisible(tester, find.text('Picked Up'));

      expect(backend.calls, ['pickedUp:d1']);
      expect(find.text('Go to the customer'), findsOneWidget);
      expect(find.text('Asha'), findsOneWidget);
      expect(find.text('Collect in cash'), findsOneWidget);
      expect(find.text('₹455'), findsOneWidget);
    });

    testWidgets('hands directions to a maps app, for the leg it is on', (
      tester,
    ) async {
      final backend = delivering(DeliveryStatus.accepted);
      await pumpApp(tester, backend);
      await tapVisible(tester, find.textContaining('in progress'));

      await tapVisible(tester, find.text('Navigate'));
      backend.deliveries.single.status = DeliveryStatus.pickedUp;
      backend.notify();
      await settle(tester);
      await tapVisible(tester, find.text('Navigate'));

      expect(backend.opened.map((uri) => uri.queryParameters['destination']), [
        '26.88,75.785',
        '26.9,75.79',
      ]);
      expect(backend.opened.first.host, 'www.google.com');
    });

    testWidgets('calls the customer', (tester) async {
      final backend = delivering(DeliveryStatus.pickedUp);
      await pumpApp(tester, backend);
      await tapVisible(tester, find.textContaining('in progress'));

      await tapVisible(tester, find.text('CALL'));

      expect(backend.opened, [Uri(scheme: 'tel', path: '+919876543210')]);
    });

    testWidgets('a wrong code is refused with the backend\'s reason', (
      tester,
    ) async {
      final backend = delivering(DeliveryStatus.pickedUp);
      await pumpApp(tester, backend);
      await tapVisible(tester, find.textContaining('in progress'));

      await _enterCode(tester, '0000');

      expect(backend.calls, ['deliver:d1:0000']);
      expect(
        find.text('That code is not correct. 4 tries left.'),
        findsOneWidget,
      );
      expect(find.text('Enter the delivery code'), findsOneWidget);
      expect(backend.deliveries.single.status, DeliveryStatus.pickedUp);
    });

    testWidgets('the right code completes it and credits the earning', (
      tester,
    ) async {
      final backend = delivering(DeliveryStatus.pickedUp);
      await pumpApp(tester, backend);
      await tapVisible(tester, find.textContaining('in progress'));

      await _enterCode(tester, '4821');

      expect(backend.calls, ['deliver:d1:4821']);
      expect(find.text('Duty Status'), findsOneWidget);
      expect(
        find.text('Delivered. ₹35 added to your earnings.'),
        findsOneWidget,
      );
      expect(find.text('1 delivery'), findsOneWidget);
      expect(find.text('₹35'), findsOneWidget);
      expect(find.textContaining('in progress'), findsNothing);
    });

    testWidgets('shares the partner\'s position with the buyer on the way', (
      tester,
    ) async {
      // Off duty, but with a delivery to finish: still reported.
      final backend = TestBackend();
      backend.offer().status = DeliveryStatus.pickedUp;
      await pumpApp(tester, backend);

      backend.positions.add(const GeoPoint(26.895, 75.788));
      await settle(tester);

      expect(backend.positionListeners, 1);
      expect(
        backend.deliveries.single.currentLocation,
        const GeoPoint(26.895, 75.788),
      );
      expect(backend.partnerLocations, [const GeoPoint(26.895, 75.788)]);
    });

    testWidgets('a partner standing still is shown to the buyer at once', (
      tester,
    ) async {
      final backend = _onDuty();
      await pumpApp(tester, backend);
      backend.offer();
      await settle(tester);
      expect(backend.deliveries.single.currentLocation, isNull);

      // No new position arrives: the partner has not moved.
      await tapVisible(tester, find.textContaining('Accept'));

      expect(
        backend.deliveries.single.currentLocation,
        const GeoPoint(26.881, 75.786),
      );
    });

    testWidgets('an unanswered offer is not shared with the buyer', (
      tester,
    ) async {
      final backend = _onDuty();
      backend.offer();
      await pumpApp(tester, backend);

      backend.positions.add(const GeoPoint(26.895, 75.788));
      await settle(tester);

      expect(backend.deliveries.single.currentLocation, isNull);
      expect(backend.partnerLocations, hasLength(1));
    });
  });
}
