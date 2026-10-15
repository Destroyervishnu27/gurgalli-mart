# Gurgalli Mart — Admin Web

The admin panel, in a browser. This folder is a thin shell: `lib/main.dart`
starts Firebase and runs the shared admin app. Every screen, and all the
tests of how the panel behaves, live in `shared/gurgalli_admin`. See that
package's README for what the panel does.

- Dart package: `gurgalli_admin_web`
- Firebase project: `gurgalli-mart-dev`
- Firebase web app id: `1:303288025870:web:ff60101251f576c8c9cd5f`

```
lib/
  main.dart                 Firebase start-up; runs AdminApp
  firebase_options_dev.dart Firebase config for the dev project
```

## Running it locally

```
flutter pub get
flutter run -d chrome
```

## Signing in

Email and password, and the account must have been made an admin. Use
"Forgot password?" on the login screen to set or change a password.

To make an account an admin, see `firebase/README.md`, "Making someone an
admin". The account must exist first (Firebase console → Authentication →
Add user).

## Deploying

Build, then deploy from `firebase/`. The deploy copies the build into
`firebase/hosting/admin` by itself.

```
flutter build web --release

cd ../../firebase
firebase deploy --only hosting:admin --project dev
```

That publishes https://gurgalli-admin-dev.web.app, the dev project's admin
site (the `admin` hosting target in `firebase/.firebaserc`). It does not
expire.

## Tests

```
flutter analyze
flutter test
```
