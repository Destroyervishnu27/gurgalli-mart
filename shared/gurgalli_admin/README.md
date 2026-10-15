# gurgalli_admin

Gurgalli Mart's admin panel. The Admin Web app and the Admin Mobile app are both
this package: each app's own folder holds only its `main.dart`, its Firebase
options, and its platform project.

```dart
runApp(const ProviderScope(child: AdminApp()));
```

The panel lays itself out for the window it is in: a side menu beside the
page at 900 px and wider, a drawer below that.

## What it does

| Section | What an admin does there |
|---|---|
| Dashboard | Today's orders and sales, orders in progress, approvals waiting, low stock |
| Catalogue | List, add, edit, delete products; the pricing form |
| Categories | Categories and sub-categories |
| Orders | Mark packed, assign or reassign a partner, hand over a pickup, cancel, refund |
| Inventory | Stock levels and reorder alerts |
| Delivery Zones | Draw a zone: a store on the map and a radius |
| Delivery Partners | KYC review, cash handed in, payout requests |
| Users | Buyer accounts; wholesaler approval |
| Promotions | Coupons |
| Analytics | Sales split by retail and wholesale; best sellers |
| Settings | Fees, slot hours, partner pay, support phone |

## Who can use it

Sign-in is email and password. Signing in is not enough: the account must
carry the `admin: true` claim (see `firebase/README.md`, "Making someone an
admin"), or the panel shows "This account is not an admin". That check
decides only what the panel shows. What an account may read and change is
enforced by the security rules and the Cloud Functions.

## Pricing

The product form records what the business owner's pricing model needs: one
MRP, a retail discount off it, a wholesale price, an optional wholesale
minimum quantity, and the purchase price. It deliberately works out no
price. What a buyer pays is resolved by the server from these entries; the
catalogue table shows the entries themselves.

## How it is built

```
lib/src/
  app.dart               AdminApp: MaterialApp with the shared theme
  router.dart            Routes; only a signed-in admin gets past the login screens
  providers.dart         Every dependency and every live list, as providers
  session/               Who is signed in, and whether they are an admin
  widgets/               Page frame, tables, dialogs, the zone map
  features/              One folder per section
```

Models, Firebase calls, and the theme come from `shared/gurgalli_shared`.
The decisions that must keep several documents in step (cancel, refund,
assign, approve) go through `AdminService`, which calls Cloud Functions.

The zone map uses OpenStreetMap tiles through `flutter_map`: no API key and
no usage charge.

## Tests

```
flutter analyze
flutter test
```

The tests run the whole panel against in-memory fakes (`test/fakes.dart`),
at a browser size and once at a phone size.

## Not built yet

- Banner scheduling and push or SMS campaigns (Promotions has coupons only).
- Bulk catalogue upload from CSV or Excel.
- Roles (Store Manager, Support, Finance): every admin can do everything.
- A coupon's validity dates: the form keeps a coupon's existing dates but
  cannot set them.
- Analytics is worked out in the browser from the most recent 200 orders.
