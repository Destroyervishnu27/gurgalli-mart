# The Mart — Delivery Boy App ("The Mart Partner")

The app delivery partners use (Android and iOS). It delivers orders from
both the Customer App and the Wholesaler App, and does not need to know
which one an order came from.

- Android application id / iOS bundle id: `com.themart.delivery`
- Dart package: `the_mart_delivery`
- Name on the phone: "Mart Partner"
- Firebase project: `the-mart-app-dev`

## What it does

1. **Sign in** with a mobile number and OTP.
2. **KYC**: name, an identity proof, vehicle and its document, and a bank
   account for payouts. The partner then waits on "Your documents are under
   review" until an admin approves them.
3. **Duty Home**: the duty toggle, today's earnings, and a map. Orders are
   only offered while the partner is on duty.
4. **An order on offer** takes over the screen: what it pays, where it goes,
   Accept or Reject against a 60-second countdown. Left unanswered, it is
   rejected so it can go to someone else.
5. **The delivery**: to the store, where the partner ticks off each item,
   then to the buyer, where the buyer's 4-digit code completes it. The
   partner collects the bill in cash.
6. **My Deliveries**, **My Earnings** (balance, cash to hand in, withdrawal
   requests), and **Account** (details, support, emergency SOS).

Everything that changes a delivery, the duty toggle, and withdrawals go
through Cloud Functions (`DeliveryService` in the shared package); the app
cannot do any of it by writing to the database. See `firebase/README.md`.

## Where the code is

```
lib/
  main.dart                  Firebase start-up
  firebase_options_dev.dart  Firebase config for the dev project
  src/
    app.dart                 The MaterialApp
    providers.dart           Every backend and device dependency, as providers
    router.dart              Routes, and which screen each session state may see
    session/                 Who is signed in, and their deliveries, live
    location/                GPS, position reporting, and the map
    deliveries/              Small helpers: totals, distances, references
    features/                One folder per screen
```

Models, Firebase calls, the theme, and the login and OTP screens come from
`shared/theMart_shared`. Do not copy any of them into this folder.

## Running it

Two files this app needs are deliberately not in the repo. On a fresh clone,
create them once:

1. **`android/app/google-services.json`** (Firebase config for Android):

   ```
   firebase apps:sdkconfig android 1:280241504408:android:497d606cc9a91f51ec90ed --project the-mart-app-dev -o android/app/google-services.json
   ```

2. **The Maps key**, in `android/local.properties`:

   ```
   MAPS_API_KEY=<the key string>
   ```

   It is the same key as the buyer apps', "The Mart Maps (dev)", which
   allows `com.themart.delivery` too. A new machine's debug SHA-1 must be
   added to that key and to this Android app in Firebase (needed for phone
   sign-in):

   ```
   firebase apps:android:sha:create 1:280241504408:android:497d606cc9a91f51ec90ed <SHA-1> --project the-mart-app-dev
   ```

Then, with an Android phone connected or an emulator that has Google Play
services:

```
flutter pub get
flutter run
```

### Signing in during development

Use the test number `99999 00003`, code `123456`, so no SMS is sent. The
numbers ending `00001` and `00002` are the test customer and wholesaler. (A
phone number can be both a buyer and a partner, so any number works; a
separate one just keeps the test accounts apart.)

### Getting approved during development

There is no Admin panel yet (Phase 6). Until it exists, set `kycStatus` to
`approved` on the partner's document in the Firebase console (Firestore →
`deliveryPartners` → the partner's document). The app moves on by itself
within a second or two. To try a rejection, set it to `rejected` and add a
`rejectionReason`.

### Trying a delivery

Go on duty, then place a home-delivery order from the Customer or
Wholesaler app. The order is offered to the nearest partner on duty. The
buyer's app shows the 4-digit handover code on the order's tracking screen.

## Tests

```
flutter analyze
flutter test
```

The tests run the whole app against in-memory fakes (`test/fakes.dart`), so
they need no Firebase and no device.

## Not built yet

- Photo proof of delivery: a delivery is completed with the buyer's code
  only.
- Turn-by-turn directions inside the app: "Navigate" opens a maps app.
- A server-side timeout for offers. The app rejects an unanswered offer
  when its countdown ends, and going off duty hands it back, but an offer
  to a phone that is switched off waits until an admin reassigns it.
- Incentives, and paying withdrawals: a withdrawal is a request an admin
  pays by hand.
- Handing in collected cash: the app shows the amount; settling it is for
  the Admin panel.

## iOS

The iOS project is configured (bundle id, location permission text, Maps key
hook in `AppDelegate.swift`) but has never been built: that needs a Mac.
Before the first iOS build it still needs `GoogleService-Info.plist`, an
iOS-restricted Maps key supplied as the `MAPS_API_KEY` build setting, the
APNs setup that phone sign-in and push notifications require, photo-library
permission text for choosing KYC documents, and background location
permission text if positions should keep being reported while the app is in
the background.
