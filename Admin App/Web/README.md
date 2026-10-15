# Gurgalli Mart — Admin Web

The admin panel, in a browser. This folder is a thin shell: `lib/main.dart`
starts Firebase and runs the shared admin app. Every screen, and all the
tests of how the panel behaves, live in `shared/theMart_admin`. See that
package's README for what the panel does.

- Dart package: `the_mart_admin_web`
- Firebase project: `the-mart-app-dev`
- Firebase web app id: `1:280241504408:web:5df4fe9d7b72a39dec90ed`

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
firebase hosting:channel:deploy dev --project dev --expires 30d   # a preview link
firebase deploy --only hosting --project dev                      # the project's main site
```

## Tests

```
flutter analyze
flutter test
```
