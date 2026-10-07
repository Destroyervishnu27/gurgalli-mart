# theMart_buyer

The shopping app shared by The Mart's two buyer apps. The Customer App and
the Wholesaler App are separate, independently installed apps, and each is
this package run with its own `BuyerAppConfig`:

```dart
runApp(
  ProviderScope(
    overrides: [buyerConfigProvider.overrideWithValue(BuyerAppConfig.customer)],
    child: const BuyerApp(),
  ),
);
```

The config fixes the account type the app serves and its wording. It is set
once in the app's `main` and cannot change while the app runs, so there is
no Customer/Wholesaler toggle anywhere. The server prices by the account
type stored on the user, never by anything the app sends.

An app's own folder holds only what must differ per app: its `main.dart`,
its Firebase options, and its Android and iOS projects.

## Structure

```
lib/src/
  buyer_config.dart         What differs between the Customer and Wholesaler apps
  app.dart                  BuyerApp: MaterialApp with the shared theme
  router.dart               Routes, and which session state may be where
  providers.dart            Every backend/device dependency, overridable in tests
  session/                  Who is signed in and where they want delivery
  location/                 GPS + geocoder wrapper, and the map widget
  catalogue/                Catalogue streams, the price cache, product tiles
  cart/                     The cart, saved in carts/{uid}
  checkout/                 Slots, the bill preview, and placing an order
  orders/                   Order streams, status wording, the tracking map
  features/auth/            Splash, Login, OTP
  features/location/        Set Delivery Location, Out of Service Area
  features/shell/           Bottom navigation: Home, Categories, Cart, Orders, Account
  features/home/            Home: banners, categories, deals
  features/catalogue/       Categories, product list, product detail
  features/cart/            Cart tab: items, bill, proceed to checkout
  features/checkout/        Choose Fulfilment, Checkout, Order Confirmed
  features/orders/          Order history, order tracking, rate order
  features/search/          Search with trending terms
  features/offers/          Available coupons (the wallet is not built)
  features/account/         Account: name, recent orders, reorder, sign out
```

Models, Firebase calls, theme, and common widgets come from
`shared/theMart_shared`; nothing here duplicates them.

## How the onboarding flow is enforced

`SessionController` works out one of six states (loading, failed, signed
out, wrong account type, needs location, ready) and the router sends the
shopper to the only screens that state allows. A screen never decides for
itself that the shopper may move on:

- OTP success changes the session, and the router leaves the OTP screen.
- Every address, typed, pinned, or saved, is checked by the
  `checkServiceability` Cloud Function before it is accepted. Outside every
  zone means the Out of Service Area screen, never Home.
- The last-used address is checked again on every launch, because zones can
  be changed or switched off.
- A number that belongs to a wholesaler account is turned away, since one
  number has one account and letting it in would show wholesale prices here.

## How prices reach the screen

Products carry no price. `PriceCache` (`catalogue/price_cache.dart`) asks
the `resolveProductPrice` Cloud Function for the products on screen, up to
50 at a time, sending product ids only, and keeps the answers for the
signed-in shopper. A card shows a placeholder and cannot be added to the
cart until its price has arrived. Sorting by price or discount uses these
resolved prices. The cache is emptied at sign-out.

The cart stores product ids and quantities only; the server prices the
order again when it is placed.

## How an order is placed

The app writes a bare order (product ids, quantities, address or pickup
point, optional slot, Cash on Delivery) and then watches it. The
`onOrderCreate` Cloud Function prices it, checks the zone, stock, and
slot, and turns it into `confirmed` or `cancelled`. The Order Confirmed
screen shows the server's bill, not the app's preview. If the server has
not answered in 40 seconds the shopper is sent to Orders instead of being
left on a spinner.

## Tests

Run from this folder:

```
flutter analyze
flutter test
```

The tests run the whole app against fakes (`test/fakes.dart`,
`test/catalogue_fakes.dart`) for sign-in, the user store, the zone check,
the device's GPS and geocoder, the catalogue, the cart, and the price
resolver.
