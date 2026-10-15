import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';
import 'package:gurgalli_buyer/src/location/location_service.dart';

import 'fakes.dart';

Finder _field(String label) => find.widgetWithText(TextFormField, label);

Future<void> _signIn(WidgetTester tester, {String code = '123456'}) async {
  await tester.enterText(find.byType(TextField), '9876543210');
  await tester.tap(find.text('Continue'));
  await settle(tester);
  await tester.enterText(find.byType(TextField), code);
  await settle(tester);
}

void main() {
  group('login', () {
    testWidgets('a signed-out shopper lands on the login screen', (
      tester,
    ) async {
      await pumpApp(tester, TestBackend());

      expect(find.text('Welcome to Gurgalli Mart'), findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);
    });

    testWidgets('rejects a number that is not a 10-digit mobile', (
      tester,
    ) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);

      await tester.enterText(find.byType(TextField), '12345');
      await tester.tap(find.text('Continue'));
      await settle(tester);

      expect(
        find.text('Enter a valid 10-digit mobile number.'),
        findsOneWidget,
      );
      expect(backend.auth.codesSentTo, isEmpty);
    });

    testWidgets('sends the code to the number in international format', (
      tester,
    ) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);

      await tester.enterText(find.byType(TextField), '9876543210');
      await tester.tap(find.text('Continue'));
      await settle(tester);

      expect(backend.auth.codesSentTo, ['+919876543210']);
      expect(find.text('Verify your number'), findsOneWidget);
      expect(find.textContaining('+919876543210'), findsOneWidget);
    });

    testWidgets('shows why a code could not be sent', (tester) async {
      final backend = TestBackend()
        ..auth.sendError = FirebaseAuthException(code: 'too-many-requests');
      await pumpApp(tester, backend);

      await tester.enterText(find.byType(TextField), '9876543210');
      await tester.tap(find.text('Continue'));
      await settle(tester);

      expect(find.textContaining('Too many attempts'), findsOneWidget);
      expect(find.text('Welcome to Gurgalli Mart'), findsOneWidget);
    });

    testWidgets('a wrong code keeps the shopper on the OTP screen', (
      tester,
    ) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);

      await _signIn(tester, code: '000000');

      expect(find.textContaining('That code is not correct'), findsOneWidget);
      expect(find.text('Verify your number'), findsOneWidget);
      expect(backend.users.users, isEmpty);
    });
  });

  group('new shopper', () {
    testWidgets('goes from login to Home without choosing an account type', (
      tester,
    ) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);

      await _signIn(tester);

      // Straight to the delivery location; no account-type step exists.
      expect(find.text('Set your location'), findsOneWidget);
      final created = backend.users.users.values.single;
      expect(created.accountType, AccountType.customer);
      expect(created.phone, '+919876543210');
      expect(created.wholesaleApprovalStatus, isNull);

      // The map opens away from the store; go to the shopper's own location.
      await tester.tap(find.text('Use my current location'));
      await settle(tester);
      await tester.tap(find.text('Confirm location'));
      await settle(tester);

      expect(find.text('Complete your address'), findsOneWidget);
      await tester.enterText(_field('House / flat / building'), 'Flat 4B');
      await tester.tap(find.text('Save address'));
      await settle(tester);

      expect(find.text('Shop by Category'), findsOneWidget);
      expect(
        find.text('Home - 80 Feet Road, Mahesh Nagar, Jaipur'),
        findsOneWidget,
      );
      final address = backend.users.users.values.single.addresses.single;
      expect(address.line1, 'Flat 4B');
      expect(address.line2, '80 Feet Road, Mahesh Nagar');
      expect(address.city, 'Jaipur');
      expect(address.pincode, '302015');
      expect(address.lat, FakeServiceabilityService.store.lat);
    });

    testWidgets('must fill in the house number before the address is saved', (
      tester,
    ) async {
      final backend = TestBackend.withCustomer();
      await pumpApp(tester, backend);

      await tester.tap(find.text('Use my current location'));
      await settle(tester);
      await tester.tap(find.text('Confirm location'));
      await settle(tester);
      await tester.tap(find.text('Save address'));
      await settle(tester);

      expect(find.text('Required'), findsOneWidget);
      expect(backend.users.users['uid-1']!.addresses, isEmpty);
    });
  });

  group('delivery zones', () {
    testWidgets('an address outside every zone gets the out-of-area screen, '
        'not Home', (tester) async {
      final backend = TestBackend.withCustomer()
        ..location.gpsPosition = farAway;
      await pumpApp(tester, backend);

      await tester.tap(find.text('Use my current location'));
      await settle(tester);
      await tester.tap(find.text('Confirm location'));
      await settle(tester);

      expect(find.text("Sorry, we don't deliver here yet"), findsOneWidget);
      expect(find.text('Complete your address'), findsNothing);
      expect(backend.users.users['uid-1']!.addresses, isEmpty);
      expect(backend.serviceability.checked.last.lat, farAway.lat);
    });

    testWidgets('"Choose a Different Address" goes back to the map', (
      tester,
    ) async {
      final backend = TestBackend.withCustomer()
        ..location.gpsPosition = farAway;
      await pumpApp(tester, backend);
      await tester.tap(find.text('Use my current location'));
      await settle(tester);
      await tester.tap(find.text('Confirm location'));
      await settle(tester);

      await tester.tap(find.text('Choose a Different Address'));
      await settle(tester);

      expect(find.text('Set your location'), findsOneWidget);
      expect(find.text("Sorry, we don't deliver here yet"), findsNothing);
    });

    testWidgets('"Notify Me" records the shopper and the location once', (
      tester,
    ) async {
      final backend = TestBackend.withCustomer()
        ..location.gpsPosition = farAway;
      await pumpApp(tester, backend);
      await tester.tap(find.text('Use my current location'));
      await settle(tester);
      await tester.tap(find.text('Confirm location'));
      await settle(tester);

      await tester.tap(find.text('Notify Me When We Launch Here'));
      await settle(tester);

      expect(find.text("We'll let you know"), findsOneWidget);
      final request = backend.launchInterest.requests.single;
      expect(request.userId, 'uid-1');
      expect(request.phone, '+919876543210');
      expect(request.lat, farAway.lat);
      expect(request.lng, farAway.lng);

      // The button is now disabled, so a second tap records nothing more.
      await tester.tap(find.text("We'll let you know"));
      await settle(tester);
      expect(backend.launchInterest.requests, hasLength(1));
    });

    testWidgets('a searched place moves the pin there', (tester) async {
      final backend = TestBackend.withCustomer()
        ..location.places['Mansarovar'] = const MapPoint(26.865, 75.76);
      await pumpApp(tester, backend);

      await tester.enterText(find.byType(TextField), 'Mansarovar');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await settle(tester);

      expect(find.text('map@26.8650,75.7600'), findsOneWidget);
    });

    testWidgets('says so when a searched place is not found', (tester) async {
      await pumpApp(tester, TestBackend.withCustomer());

      await tester.enterText(find.byType(TextField), 'Atlantis');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await settle(tester);

      expect(
        find.textContaining('We could not find “Atlantis”'),
        findsOneWidget,
      );
    });

    testWidgets('explains a denied location permission', (tester) async {
      final backend = TestBackend.withCustomer()
        ..location.gpsFailure = LocationFailure.permissionDenied;
      await pumpApp(tester, backend);

      await tester.tap(find.text('Use my current location'));
      await settle(tester);

      expect(find.textContaining('Allow location access'), findsOneWidget);
    });

    testWidgets('does not accept an address when the zone check fails', (
      tester,
    ) async {
      final backend = TestBackend.withCustomer();
      await pumpApp(tester, backend);
      backend.serviceability.error = Exception('offline');

      await tester.tap(find.text('Confirm location'));
      await settle(tester);

      expect(
        find.textContaining('We could not check that address'),
        findsOneWidget,
      );
      expect(find.text('Complete your address'), findsNothing);
      expect(find.text('Set your location'), findsOneWidget);
    });
  });

  group('returning shopper', () {
    testWidgets('with a serviceable saved address goes straight to Home', (
      tester,
    ) async {
      final backend = TestBackend.withCustomer(addresses: [savedAddress()]);
      await pumpApp(tester, backend);

      expect(find.text('Shop by Category'), findsOneWidget);
      expect(find.text('Home - Mahesh Nagar, Jaipur'), findsOneWidget);
      expect(backend.serviceability.checked, hasLength(1));
    });

    testWidgets('is asked for a location again if the saved address is no '
        'longer in a zone', (tester) async {
      final backend = TestBackend.withCustomer(
        addresses: [savedAddress(at: farAway)],
      );
      await pumpApp(tester, backend);

      expect(find.text('Set your location'), findsOneWidget);
      expect(find.text('Saved Addresses'), findsOneWidget);
      expect(find.text('Not serviceable'), findsOneWidget);
      expect(find.text('Shop by Category'), findsNothing);
    });

    testWidgets('can pick a serviceable saved address', (tester) async {
      final backend = TestBackend.withCustomer(
        addresses: [
          savedAddress(id: 'far', label: 'Work', at: farAway),
          savedAddress(id: 'near', label: 'Home'),
        ],
      );
      await pumpApp(tester, backend);
      expect(find.text('Serviceable'), findsOneWidget);
      expect(find.text('Not serviceable'), findsOneWidget);

      await tester.tap(find.text('Home'));
      await settle(tester);

      expect(find.text('Home - Mahesh Nagar, Jaipur'), findsOneWidget);
      // The chosen address moves to the front, so it is used next launch.
      expect(backend.users.users['uid-1']!.addresses.first.id, 'near');
      expect(backend.users.users['uid-1']!.addresses, hasLength(2));
    });

    testWidgets('picking an unserviceable saved address shows the '
        'out-of-area screen', (tester) async {
      final backend = TestBackend.withCustomer(
        addresses: [savedAddress(id: 'far', label: 'Work', at: farAway)],
      );
      await pumpApp(tester, backend);

      await tester.tap(find.text('Work'));
      await settle(tester);

      expect(find.text("Sorry, we don't deliver here yet"), findsOneWidget);
    });

    testWidgets('can change address from Home and back out again', (
      tester,
    ) async {
      final backend = TestBackend.withCustomer(addresses: [savedAddress()]);
      await pumpApp(tester, backend);

      await tester.tap(find.text('Home - Mahesh Nagar, Jaipur'));
      await settle(tester);
      expect(find.text('Set your location'), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await settle(tester);
      expect(find.text('Shop by Category'), findsOneWidget);
    });

    testWidgets('signing out returns to login', (tester) async {
      final backend = TestBackend.withCustomer(addresses: [savedAddress()]);
      await pumpApp(tester, backend);

      await tester.tap(find.text('Account'));
      await settle(tester);
      await tester.tap(find.text('Sign out'));
      await settle(tester);

      expect(find.text('Welcome to Gurgalli Mart'), findsOneWidget);
    });

    testWidgets('the phone gets the shopper\'s order updates while they are '
        'signed in, and stops at sign-out', (tester) async {
      final backend = TestBackend.withCustomer(addresses: [savedAddress()]);
      await pumpApp(tester, backend);

      expect(backend.push.registered, ['uid-1']);
      expect(backend.push.unregistered, isEmpty);

      await tester.tap(find.text('Account'));
      await settle(tester);
      await tester.tap(find.text('Sign out'));
      await settle(tester);

      expect(backend.push.unregistered, ['uid-1']);
    });

    testWidgets('a signed-out phone is registered for nobody', (tester) async {
      final backend = TestBackend();
      await pumpApp(tester, backend);

      expect(backend.push.registered, isEmpty);
    });
  });

  group('account safety', () {
    testWidgets('a wholesaler account is turned away, and sees no location '
        'or Home screen', (tester) async {
      final backend = TestBackend.withCustomer(
        accountType: AccountType.wholesaler,
        addresses: [savedAddress()],
      );
      await pumpApp(tester, backend);

      expect(find.text('This number is a wholesale account'), findsOneWidget);
      expect(find.text('Shop by Category'), findsNothing);
      expect(backend.serviceability.checked, isEmpty);
      // The existing account is left exactly as it was.
      expect(backend.users.users['uid-1']!.accountType, AccountType.wholesaler);

      await tester.tap(find.text('Use a different number'));
      await settle(tester);
      expect(find.text('Welcome to Gurgalli Mart'), findsOneWidget);
    });

    testWidgets('a failed start offers a retry that works', (tester) async {
      final backend = TestBackend.withCustomer(addresses: [savedAddress()])
        ..users.getError = Exception('offline');
      await pumpApp(tester, backend);

      expect(find.textContaining('We could not connect'), findsOneWidget);

      await tester.tap(find.text('Try again'));
      await settle(tester);
      expect(find.text('Shop by Category'), findsOneWidget);
    });
  });
}
