import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import 'fakes.dart';

Finder _field(String label) => find.widgetWithText(TextFormField, label);

Future<void> _fillKycForm(WidgetTester tester) async {
  await tester.enterText(_field('Full Name'), 'Ravi Kumar');
  await tapVisible(tester, find.byType(DropdownButton<String>));
  await tester.tap(find.text('Scooter').last);
  await settle(tester);
  await tester.enterText(_field('Vehicle Number'), 'rj14 ab 1234');
  await tester.enterText(_field('Account Holder Name'), 'Ravi Kumar');
  await tester.enterText(_field('Account Number'), '123456789012');
  await tester.enterText(_field('IFSC Code'), 'sbin0001234');
}

void main() {
  group('sign-in', () {
    testWidgets('a signed-out partner lands on the login screen', (
      tester,
    ) async {
      await pumpApp(tester, TestBackend(signedIn: false, registered: false));

      expect(find.text('Gurgalli Partner'), findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);
    });

    testWidgets(
      'a first sign-in registers a pending partner and asks for KYC',
      (tester) async {
        final backend = TestBackend(signedIn: false, registered: false);
        await pumpApp(tester, backend);

        await tester.enterText(find.byType(TextField), '9999900003');
        await tester.tap(find.text('Continue'));
        await settle(tester);
        await tester.enterText(find.byType(TextField), '123456');
        await settle(tester);

        expect(find.text('Register as a partner'), findsOneWidget);
        expect(backend.partner!.kycStatus, KycStatus.pending);
        expect(backend.partner!.phone, '+919999900003');
        expect(backend.partner!.isOnline, isFalse);
        expect(backend.pushRegistered, [TestBackend.uid]);
      },
    );
  });

  group('KYC', () {
    testWidgets('sends the details and both documents for review', (
      tester,
    ) async {
      final backend = TestBackend(withKyc: false, kycStatus: 'pending');
      await pumpApp(tester, backend);

      await _fillKycForm(tester);
      await tapVisible(tester, find.text('Identity proof'));
      await tapVisible(tester, find.text('Vehicle document'));
      await tapVisible(tester, find.text('Submit for Approval'));

      expect(find.text('Your documents are under review'), findsOneWidget);
      expect(backend.uploads.map((upload) => upload.path), [
        'deliveryPartners/p1/kyc/document.jpg',
        'deliveryPartners/p1/kyc/document.jpg',
      ]);
      final partner = backend.partner!;
      expect(partner.name, 'Ravi Kumar');
      expect(partner.vehicleType, 'scooter');
      expect(partner.vehicleNumber, 'RJ14 AB 1234');
      expect(partner.idProofUrl, isNotEmpty);
      expect(partner.vehicleDocUrl, isNotEmpty);
      expect(partner.bank!.ifsc, 'SBIN0001234');
      expect(partner.kycStatus, KycStatus.pending);
      expect(backend.kycResubmitted, isFalse);
    });

    testWidgets('will not submit without an identity proof', (tester) async {
      final backend = TestBackend(withKyc: false, kycStatus: 'pending');
      await pumpApp(tester, backend);

      await _fillKycForm(tester);
      await tapVisible(tester, find.text('Submit for Approval'));

      expect(
        find.text('Upload an identity proof so we can verify you.'),
        findsOneWidget,
      );
      expect(backend.uploads, isEmpty);
      expect(backend.partner!.hasKycDetails, isFalse);
    });

    testWidgets('checks the bank details', (tester) async {
      final backend = TestBackend(withKyc: false, kycStatus: 'pending');
      await pumpApp(tester, backend);

      await _fillKycForm(tester);
      await tester.enterText(_field('Account Number'), '123');
      await tester.enterText(_field('IFSC Code'), 'SBIN12');
      await tapVisible(tester, find.text('Submit for Approval'));

      expect(
        find.text('Enter the account number, 9 to 18 digits'),
        findsOneWidget,
      );
      expect(find.text('An IFSC looks like SBIN0001234'), findsOneWidget);
      expect(backend.partner!.hasKycDetails, isFalse);
    });

    testWidgets('a bicycle needs no number plate or licence', (tester) async {
      final backend = TestBackend(withKyc: false, kycStatus: 'pending');
      await pumpApp(tester, backend);

      await _fillKycForm(tester);
      await tapVisible(tester, find.byType(DropdownButton<String>));
      await tester.tap(find.text('Bicycle').last);
      await settle(tester);

      expect(_field('Vehicle Number'), findsNothing);
      expect(find.text('Vehicle document'), findsNothing);

      await tapVisible(tester, find.text('Identity proof'));
      await tapVisible(tester, find.text('Submit for Approval'));

      expect(find.text('Your documents are under review'), findsOneWidget);
      expect(backend.partner!.vehicleType, 'bicycle');
      expect(backend.uploads, hasLength(1));
    });

    testWidgets('refuses a document over 10 MB', (tester) async {
      final backend = TestBackend(withKyc: false, kycStatus: 'pending')
        ..pickedDocument = PickedDocument(
          name: 'huge.pdf',
          bytes: Uint8List(maxDocumentBytes + 1),
          contentType: 'application/pdf',
        );
      await pumpApp(tester, backend);

      await tapVisible(tester, find.text('Identity proof'));

      expect(
        find.text('That file is too large. The limit is 10 MB.'),
        findsOneWidget,
      );
    });

    testWidgets('says so when the details cannot be sent', (tester) async {
      final backend = TestBackend(withKyc: false, kycStatus: 'pending');
      await pumpApp(tester, backend);

      await _fillKycForm(tester);
      await tapVisible(tester, find.text('Identity proof'));
      await tapVisible(tester, find.text('Vehicle document'));
      backend.nextError = Exception('offline');
      await tapVisible(tester, find.text('Submit for Approval'));

      expect(
        find.text('We could not send your details. Please try again.'),
        findsOneWidget,
      );
      expect(find.text('Register as a partner'), findsOneWidget);
    });
  });

  group('approval', () {
    testWidgets('a partner under review cannot reach the duty screen', (
      tester,
    ) async {
      await pumpApp(tester, TestBackend(kycStatus: 'pending'));

      expect(find.text('Your documents are under review'), findsOneWidget);
      expect(find.text('Duty Status'), findsNothing);
    });

    testWidgets('the app moves on by itself when the admin approves', (
      tester,
    ) async {
      final backend = TestBackend(kycStatus: 'pending');
      await pumpApp(tester, backend);

      backend.updatePartner({'kycStatus': 'approved'});
      await settle(tester);

      expect(find.text('Duty Status'), findsOneWidget);
      expect(find.text('You are off duty'), findsOneWidget);
    });

    testWidgets('a rejection shows the reason and allows sending again', (
      tester,
    ) async {
      final backend = TestBackend(kycStatus: 'pending');
      await pumpApp(tester, backend);

      backend.updatePartner({
        'kycStatus': 'rejected',
        'rejectionReason': 'The licence photo is blurred.',
      });
      await settle(tester);

      expect(find.text('We could not approve your documents'), findsOneWidget);
      expect(find.text('The licence photo is blurred.'), findsOneWidget);

      await tapVisible(tester, find.text('Update and resubmit'));
      expect(find.text('Register as a partner'), findsOneWidget);
      // The form comes back filled in, with the documents on file.
      expect(_field('Full Name'), findsOneWidget);
      expect(find.text('Ravi Kumar'), findsWidgets);
      expect(
        find.text('Document on file. Tap to replace it.'),
        findsNWidgets(2),
      );

      await tapVisible(tester, find.text('Vehicle document'));
      await tapVisible(tester, find.text('Submit for Approval'));

      expect(find.text('Your documents are under review'), findsOneWidget);
      expect(backend.kycResubmitted, isTrue);
      expect(backend.partner!.kycStatus, KycStatus.pending);
      expect(backend.uploads, hasLength(1));
    });

    testWidgets('offers a call to support when a number is set', (
      tester,
    ) async {
      final backend = TestBackend(kycStatus: 'pending')
        ..supportPhone = '+911412345678';
      await pumpApp(tester, backend);

      await tapVisible(tester, find.text('Contact Support'));

      expect(backend.opened, [Uri(scheme: 'tel', path: '+911412345678')]);
    });

    testWidgets('signing out returns to login', (tester) async {
      final backend = TestBackend(kycStatus: 'pending');
      await pumpApp(tester, backend);

      await tapVisible(tester, find.text('Sign out'));

      expect(find.text('Continue'), findsOneWidget);
      expect(backend.auth.signedOut, isTrue);
      expect(backend.pushUnregistered, [TestBackend.uid]);
    });
  });
}
