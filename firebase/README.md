# firebase/

Gurgalli Mart's backend: Firestore and Storage security rules, and the Cloud
Functions (TypeScript, in `functions/`). This folder is the only place rules
and functions live.

## Projects

| Alias | Project ID | Use |
|---|---|---|
| `dev` (default) | `gurgalli-mart-dev` | Integration checks |
| `staging` | `gurgalli-mart-staging` | Internal QA builds |
| `prod` | `gurgalli-mart-prod` | Live apps |

Day-to-day work uses the emulators under the project id `demo-gurgalli-mart`,
which cannot touch any real project.

## Cloud Functions

All run in `asia-south1` (Mumbai).

| Function | Kind | What it does |
|---|---|---|
| `resolveProductPrice` | callable | Returns `{ mrp, finalPrice, minQty }` for the caller's own account type. Takes `{ productId }` or `{ productIds }` (up to 50). |
| `checkServiceability` | callable | Returns `{ serviceable, zoneId, storeId }` for `{ lat, lng }`, by Haversine distance to every active zone. |
| `onOrderCreate` | Firestore trigger | Validates and prices a new order, reserves stock, writes totals, and offers a home delivery to the nearest free delivery partner. Cancels it with a reason if any check fails. |
| `onOrderStatusUpdate` | Firestore trigger | Pushes a notification to the buyer when an order's status changes. |
| `onProductWrite` | Firestore trigger | Keeps a product's search `keywords` in step with its name. |
| `approveWholesaler` | callable, admin | Approves or rejects a wholesaler and records who decided. |
| `processRefund` | callable, admin | Refunds an order. Orders paid online are refused until a payment gateway is integrated. |
| `cancelOrder` | callable, admin | Cancels an undelivered order: `{ orderId, reason }`. Puts its stock back, closes the unpaid payment, and frees a partner holding it. |
| `assignDelivery` | callable, admin | Gives an order to a chosen partner, or moves it to another before it has left the store: `{ orderId, partnerId }`. |
| `completePickup` | callable, admin | Hands a Pickup Point order over at the counter: `{ orderId, otp }`, the buyer's code. Marks it collected and the cash taken. |
| `approveDeliveryPartner` | callable, admin | Approves or rejects a partner's KYC: `{ partnerId, decision, reason }`. A reason is required to reject. |
| `setPartnerOnline` | callable, partner | The duty toggle: `{ online, lat, lng }`. Going on duty needs approved KYC and offers the partner the oldest waiting order. |
| `updateDeliveryStatus` | callable, partner | Moves the caller's delivery forward: `{ deliveryId, action }` with `accept`, `reject`, `pickedUp`, or `deliver` (which needs `otp`, the buyer's handover code). |
| `requestWithdrawal` | callable, partner | Moves `{ amount }` from the partner's balance into a `withdrawals` request for an admin to pay. |

## Data layout decisions

These go beyond, or differ from, the data model table in the Requirements
document, and the apps rely on them:

- **Prices are not on the product document.** `products/{id}` holds catalogue
  fields and stock. The raw pricing is in `products/{id}/private/pricing`,
  readable only by admins and by functions: `purchasePrice` (the business's
  cost), `mrp`, `discountType` (`percent` or `fixed`), `discountValue`,
  `wholesalePrice`, and `wholesaleMinQty` (0 = no minimum). This is what
  makes "a buyer can never read the other price, or the purchase price"
  true.
- **How a price is worked out.** A retail customer pays the MRP minus the
  discount. An approved wholesaler pays the wholesale price. Neither is ever
  charged more than the MRP. This replaces the two-price-block model in the
  Requirements document, section 9.
- **A buyer creates a bare order** (`userId`, `items: [{productId, qty}]`,
  `fulfilmentType`, `status: "placed"`, `createdAt`, and optionally
  `address`, `pickupZoneId`, `slot: {start, end}`, `paymentMethod: "cod"`).
  Everything else on the order is written by `onOrderCreate`, which also
  creates a pending `payments` document and empties `carts/{uid}`.
- **Search.** Each product has `keywords`: the prefixes (two letters and
  up) of every word in its name, written by `onProductWrite`. Apps search
  with `array-contains` on the first typed word and narrow by the rest.
  Never write `keywords` by hand. The word-splitting rule is duplicated in
  `functions/src/lib/search.ts` and the shared package's
  `search_words.dart`; change both together (their tests share cases).
  `settings/search` holds `trending`, the suggested terms.
- **Coupons.** `coupons/{id}`: `code` (upper-case), `description`, `type`
  (`percent` or `fixed`), `value`, `minOrderValue`, `validFrom`, `validTo`,
  `usageLimit`, `usedCount`, `active`. A buyer sends only `couponCode`
  on the order. `onOrderCreate` checks it against the server's item
  total, writes `totals.discount`, and increments `usedCount` in the same
  transaction; an unusable coupon cancels the order with the reason.
  There is no per-customer limit yet.
- **Ratings.** The one change a buyer may make to an order is adding
  `rating: {stars, comment, ratedAt}`, once, after it is delivered.
- **Pickup orders** name a zone in `pickupZoneId`; the buyer collects from
  that zone's store. It only has to be an active zone.
- **Slots.** No `slot` means as soon as possible. A slot must not have
  ended and may start at most three days ahead. The hours offered to
  buyers come from `settings/checkout` (`slotStartHour`, `slotEndHour`,
  `slotHours`).
- **Payments are Cash on Delivery only.** The rules and `onOrderCreate`
  both refuse any other `paymentMethod`.
- **The delivery handover code** is at `orders/{id}/private/delivery`,
  readable only by the buyer, not on the delivery document.
- **Deliveries.** A confirmed home-delivery order has
  `awaitingPartner: true` until it is offered to a partner. An offer is a
  `deliveries/{id}` document with `status: "assigned"`, which carries
  everything the partner's app shows: the store, the drop address, the
  buyer's name and phone, `distanceKm`, `earning`, and `cashToCollect`. The
  order gets `deliveryPartnerId` and `deliveryId`, and the partner gets
  `activeDeliveryId`: a partner holds one order at a time. The status then
  moves `accepted`, `pickedUp` (the order becomes `outForDelivery`),
  `delivered`, only through `updateDeliveryStatus`; a rejected offer becomes
  `rejected` and the order goes to the next nearest free partner, never
  back to one in its `declinedBy` list. With nobody free the order waits,
  and is offered when a partner goes on duty or finishes a delivery. An
  offer the partner never answers is not withdrawn automatically: their app
  rejects it when its countdown ends, and going off duty hands it back.
- **Confirming a delivery.** `deliver` checks the 4-digit code in
  `orders/{id}/private/delivery`. Five wrong codes lock it
  (`otpAttempts`), and an admin has to step in. A correct code marks the
  order and delivery delivered, marks the Cash on Delivery payment
  `success` with `collectedBy`, and on the partner adds `earning` to
  `balance`, the bill to `cashInHand`, and one to `deliveredCount`.
- **Partner pay** is `basePay + perKmPay x km` from the store to the
  buyer, in whole rupees, from `settings/delivery` (defaults 25 and 5).
- **Delivery partners.** `deliveryPartners/{uid}` holds `name`, `phone`,
  `vehicleType`, `vehicleNumber`, `kycDocs` (`idProofUrl`,
  `vehicleDocUrl`), `bank` (`accountHolder`, `accountNumber`, `ifsc`),
  `kycStatus` (`pending`, `approved`, `rejected`) and `rejectionReason`.
  The documents are uploaded to `deliveryPartners/{uid}/kyc/` in Storage. A
  partner can edit these only until an admin approves them; after a
  rejection, sending them again returns the application to `pending`.
  `isOnline`, `balance`, `cashInHand`, `deliveredCount`, and
  `activeDeliveryId` are written only by functions. The partner's app
  writes `currentLocation` there while on duty, and on the delivery
  document during a delivery, which is what the buyer's tracking map
  follows. The same phone number may be both a buyer and a partner.
- **Withdrawals.** `withdrawals/{id}`: `partnerId`, `partnerName`,
  `amount`, `status` (`requested`, then `paid` or `rejected` by an admin),
  and a copy of the `bank` details. No money is moved by the backend.
- **What an admin changes directly, and what goes through a function.**
  Admins write the catalogue, pricing, stock, categories, zones, coupons,
  banners, and settings straight to Firestore; the rules allow it. An
  admin also marks an order `packed` (and a pickup order `outForDelivery`,
  meaning ready to collect), marks a withdrawal `paid` or
  `rejected`, and zeroes a partner's `cashInHand` when the cash is handed
  in. Anything that has to keep several documents in step (cancelling,
  refunding, assigning a partner, approving a wholesaler or a partner)
  goes through the admin callables above.
- **Stock alerts.** A product's `reorderLevel` is the stock level at which
  the admin wants to reorder; 0 means no alert. It is a catalogue field,
  not pricing.
- **Checkout fees** come from `settings/checkout` (`deliveryFee`,
  `handlingFee`); both default to 0 if the document is missing.
- **Wholesaler sign-up.** A wholesaler's `users` document also holds
  `businessName`, `gstin`, `businessAddress`, and `businessDocUrl`; the
  document itself is uploaded to `users/{uid}/business-docs/` in Storage.
  The account starts `pending` and only `approveWholesaler` (or an admin)
  can approve it. The one status change a wholesaler can make is from
  `rejected` back to `pending`, by sending their details again.
  `settings/support.phone` is the number the apps offer to call.
- **Home screen content.** `banners/{id}` (`title`, `subtitle`,
  `imageUrl`, `order`, `active`) holds the promo banners, and a product
  with `isFeatured: true` appears under "Best Deals". Both are set by
  admins. Deals are a flag rather than "biggest discount" because
  discounts live in the private pricing document and cannot be queried
  by a buyer app.
- **Launch interest.** `launchInterest/{id}` records a buyer's request to
  be told when delivery reaches a location outside every zone.
- **Admins** are accounts with the custom claim `admin: true`.
- Users and delivery partners keep device push tokens in an `fcmTokens`
  array.

## Working locally

Run these from `firebase/functions/`:

```
npm install
npm test            # build, unit tests, then all emulator tests
npm run test:unit   # pricing and zone maths only, no emulators
npm run serve       # start the emulators with the Emulator UI
npm run seed        # with the emulators running: load sample data
```

## Sample catalogue

`functions/src/scripts/sampleCatalogue.ts` is a made-up catalogue for
development: categories, products with pricing, banners, and checkout
fees. `npm run seed` loads it into the emulator, and it has also been
loaded into `gurgalli-mart-dev`. Every sample document carries
`sample: true` so it can be found and removed when real data exists.

## Store zones

The real stores and their starting delivery zones are listed in
`functions/src/scripts/zones.ts`. To create them in a project (existing
zones are never overwritten):

```
npm run seed-zones -- gurgalli-mart-dev
```

Like `set-admin`, this needs credentials against a real project. After
that first load, zones are managed from the Admin panel.

The emulators need Java 21 or newer.

## Making someone an admin

```
npm run set-admin -- gurgalli-mart-dev owner@example.com
npm run set-admin -- gurgalli-mart-dev owner@example.com --remove
```

The Admin panel signs in with email and password, so an admin is normally
named by email; a phone number (`+919876543210`) or a uid works too. The
account must already exist (Firebase console, Authentication, Add user),
and the person must sign out and back in afterwards. Against a real project this needs credentials: run
`gcloud auth application-default login` first.

## The Admin panel on Hosting

Hosting serves the Admin Web panel. It cannot publish a folder outside
this one, so `scripts/stage-admin-web.mjs` copies the build from
`Admin App/Web/build/web` into `hosting/admin` (not committed) before every
hosting deploy. Build the panel first; see `Admin App/Web/README.md`.

Sign-in providers on `gurgalli-mart-dev`: phone (the buyer and partner apps)
and email with password (the Admin panel).

## Checking security against a real project

The emulator suites test the rules and functions in isolation. To check a
deployed project the way an attacker would meet it:

```
npm run attack-check -- gurgalli-mart-dev <web-api-key> <a-users-uid> <an-order-id>
```

It signs in with only the public web API key, once as a stranger with a
freshly made email account and once as a real customer (the test phone
number), and tries to read other people's profiles, carts, orders and
handover codes, read raw pricing, rewrite an order's total, create or
resize a zone, and call the admin functions. Every attempt must be refused;
the script fails if one gets through. Run it after every rules deploy and
before a release.

Who counts as signed in: the rules accept a phone sign-in (buyers and
delivery partners) or an account with the admin claim. Email sign-up cannot
be closed without also closing phone sign-up, so an email account without
the admin claim is treated as nobody.

## Deploying

Deploy to dev only, after the emulator tests pass:

```
firebase deploy --only firestore:rules,firestore:indexes,storage --project dev
firebase deploy --only functions --project dev
```

Functions and Storage need the project to be on the Blaze plan.

If the functions deploy stops with "User code failed to load ... Timeout
after 10000", the machine was just slow to load the code. Raise the limit
and retry: set the environment variable `FUNCTIONS_DISCOVERY_TIMEOUT=120`
(PowerShell: `$env:FUNCTIONS_DISCOVERY_TIMEOUT = '120'`).

The first deploy to a brand-new project can also fail on the two
Firestore-triggered functions with an Eventarc permission error. Wait a
few minutes and deploy again.
