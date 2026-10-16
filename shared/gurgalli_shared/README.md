# gurgalli_shared

Shared Dart package for Gurgalli Mart's five Flutter apps: data models, Firebase
service wrappers, the theme (in each app's own brand colour), and common widgets. Anything that
must be identical across apps lives here once.

## Using it from an app

```yaml
# Customer App, Wholesaler App, Delivery Boy App
dependencies:
  gurgalli_shared:
    path: ../shared/gurgalli_shared

# Admin App/Mobile app, Admin App/Web (one folder deeper)
dependencies:
  gurgalli_shared:
    path: ../../shared/gurgalli_shared
```

```dart
import 'package:gurgalli_shared/gurgalli_shared.dart';
```

Each app calls `Firebase.initializeApp` itself; the services here use the
default Firebase instances unless one is passed in.

## What's inside

| Folder | Contents |
|---|---|
| `lib/src/models/` | One model per Firestore collection, plus `ResolvedPrice` and `ServiceabilityResult` for the two callable functions. |
| `lib/src/services/` | `AuthService` (phone OTP), a repository per collection, `StorageService`, `PriceResolverService`, `ServiceabilityService`, `NotificationService`, `PushRegistrar` (puts this phone's push token on the signed-in account), `startMonitoring` (see below). |
| `lib/src/theme/` | `AppTheme.light`, `AppColors`, `AppSpacing`, `AppTypography`. |
| `lib/src/widgets/` | `ProductCard`, `PriceTag`, `AppButton`, `SectionHeader`, `CategoryTile`, `AppImage`. |
| `lib/src/utils/` | `formatPrice`, `discountLabel`. |

## Pricing rule

Buyer apps render a price only from a `ResolvedPrice`, obtained from
`PriceResolverService.resolve(productId)` (or `resolveMany` for a listing).
`PriceTag` and `ProductCard` accept nothing else, and `ProductModel` carries
no price at all.

The pricing the admin enters (purchase price, MRP, discount, wholesale
price, wholesale minimum quantity) is a separate `ProductPricingModel`, stored at
`products/{id}/private/pricing`. Only the Admin apps use it
(`ProductRepository.getPricing` / `setPricing`); security rules deny that
document to every buyer.

## Crash and performance monitoring

Every mobile app calls `startMonitoring()` in `main`, straight after
`Firebase.initializeApp`. It sends uncaught errors to Firebase Crashlytics
and turns on Firebase Performance Monitoring (app start time, network
requests). A debug build collects nothing, so to see data in the Firebase
console run a release build (`flutter run --release`). It does nothing in a
browser.

Each app's Android project applies the `com.google.firebase.crashlytics`
and `com.google.firebase.firebase-perf` Gradle plugins
(`android/settings.gradle.kts` and `android/app/build.gradle.kts`).

## Development

```
flutter pub get
flutter analyze
flutter test
flutter widget-preview start   # browse the widgets in lib/src/widgets/previews.dart
```
