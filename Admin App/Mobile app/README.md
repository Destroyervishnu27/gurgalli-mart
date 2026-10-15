# Gurgalli Mart — Admin Mobile

The admin panel, on a phone (Android and iOS). It is the same panel as
Admin Web, laid out for a small screen: the menu becomes a drawer, tables
scroll sideways, and forms stack.

This folder is a thin shell: `lib/main.dart` starts Firebase and runs the
shared admin app. Every screen, and all the tests of how the panel behaves
(at a phone size too), live in `shared/gurgalli_admin`. See that package's
README for what the panel does.

- Android application id / iOS bundle id: `com.gurgallimart.admin`
- Dart package: `gurgalli_admin_mobile`
- Name on the phone: "Gurgalli Admin"
- Firebase project: `gurgalli-mart-dev`

```
lib/
  main.dart                 Firebase start-up; runs AdminApp
  firebase_options_dev.dart Firebase config for the dev project
```

## Running it

One file this app needs is deliberately not in the repo. On a fresh clone,
create it once:

```
firebase apps:sdkconfig android 1:303288025870:android:9ceb150793cb0b04c9cd5f --project gurgalli-mart-dev -o android/app/google-services.json
```

Then, with an Android phone connected or an emulator running:

```
flutter pub get
flutter run
```

Unlike the other apps it needs no Maps key: the zone map uses OpenStreetMap.

## Signing in

Email and password, and the account must have been made an admin; see
`Admin App/Web/README.md`. The same accounts work in both.

## Tests

```
flutter analyze
flutter test
```

## iOS

The iOS project is configured (bundle id, display name) but has never been
built: that needs a Mac. Before the first iOS build it still needs
`GoogleService-Info.plist` and photo-library permission text for choosing a
product image.
