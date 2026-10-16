# CLAUDE.md — Gurgalli Mart

This file is read automatically by Claude Code at the start of every session
in this repo. Keep it accurate as the project evolves — it is the fastest way
to give a new session full context without re-explaining the project.

## What this project is

Gurgalli Mart is a quick-commerce grocery delivery platform (Flutter + Firebase),
benchmarked on Swiggy Instamart with two UI patterns adapted from DMart Ready
(category rail layout, Home Delivery / Pickup Point choice). Full product
and technical spec: `docs/Gurgalli_Mart_Project_Document.docx`.
Phased build plan: `docs/Gurgalli_Mart_Development_Plan.docx`.

Read both documents before starting work on a new phase. The Development
Plan tells you what to build and in what order; the Project Document tells
you exactly how each screen should look and how the backend should behave.

## Repository structure (monorepo)

```
gurgalli-mart/
├── docs/                      Requirements doc + Development Plan (this repo's source of truth)
├── firebase/                  Firestore/Storage security rules + Cloud Functions
│   ├── firestore.rules
│   ├── firestore.indexes.json
│   ├── storage.rules
│   ├── firebase.json
│   └── functions/             Cloud Functions (Node.js/TypeScript)
├── shared/
│   ├── gurgalli_shared/        Shared Dart package: models, Firebase services, theme, widgets
│   ├── gurgalli_buyer/         The shopping app itself, shared by the Customer and Wholesaler apps
│   └── gurgalli_admin/         The admin panel itself, shared by the Admin Web and Admin Mobile apps
├── Admin App/
│   ├── Mobile app/            Flutter app — Android + iOS (Admin)
│   └── Web/                   Flutter web build of the Admin panel
├── Delivery Boy App/          Flutter app — Android + iOS
├── Customer App/              Flutter app — Android + iOS (retail customers only)
└── Wholesaler App/            Flutter app — Android + iOS (wholesale/bulk buyers only, separate from Customer App)
```

Five Flutter apps, three shared Dart packages, one Firebase backend.
`gurgalli_shared` is used by every app. `gurgalli_admin` holds every screen
of the admin panel, and lays itself out for a browser or a phone; the two
Admin App folders are thin shells that run it. Change admin behaviour in
`shared/gurgalli_admin`. `gurgalli_buyer` holds every screen
of the shopping app; the Customer App and Wholesaler App folders are thin
shells that run it with their own `BuyerAppConfig` (account type and
wording), so buyer screens are written once. Change buyer behaviour in
`shared/gurgalli_buyer`, never by copying code into an app folder. The
Customer App and the Wholesaler App are **separate, independently installable
apps** — not a mode switch inside one app. Never build a Customer/Wholesaler
toggle; that was an earlier design that was deliberately replaced.

## Platform priority: Android first

The development machine is Windows with an Android toolchain only, so every
app is built, run, and tested on Android first. Still write all code and
project configuration to work on iOS as well (keep the `ios/` folders, add
iOS permissions and Firebase config alongside the Android ones, avoid
Android-only plugins). iOS builds, on-device testing, and iOS-specific fixes
happen only after the project is successfully completed for Android.

## Non-negotiable rules

- **Never duplicate** a model, Firebase call, or theme value that belongs in
  `shared/gurgalli_shared`. Add or edit it there once; every app consumes it
  via a local path dependency (`gurgalli_shared: path: ../shared/gurgalli_shared`,
  or `../../shared/gurgalli_shared` from the two Admin App subfolders).
- **Pricing model** (confirmed by the business owner on 2026-10-06; it
  replaces the two-price-block model in the Requirements doc §9). The admin
  enters per product: purchase price (the business's cost, admin-only), MRP,
  a discount (percent or fixed), a wholesale price, and a wholesale minimum
  order quantity (default 0 = none). A retail customer pays
  MRP − discount, calculated on the server. An approved wholesaler pays the
  wholesale price.
- **Pricing rule**: client UI only ever renders `{ mrp, finalPrice }`. The
  Customer App always gets the retail price; the Wholesaler App always gets
  the wholesale price. Never compute a final price on-device, and never let
  one app read the other app's price or the purchase price. Resolution
  happens server-side via the `resolveProductPrice` Cloud Function. To
  enforce this, the raw pricing is not on the product document: it lives in
  `products/{id}/private/pricing`, which only admins and Cloud Functions can
  read. Never put a price field on `products/{id}` itself.
- **Orders**: a buyer app creates only a bare order (product ids, quantities,
  address, `status: "placed"`). Prices, totals, and stock are handled by the
  `onOrderCreate` Cloud Function — never write a total from a client.
- **Payments: Cash on Delivery only in version 1** (decided by the business
  owner on 2026-10-06). Do not integrate a payment gateway, and do not show
  UPI/card/wallet/net-banking options at checkout, until the owner says
  otherwise; online payments are planned for version 2. Ignore the
  Requirements doc's payment options and the Development Plan's "Payment
  integration" steps for now.
- **Delivery zones**: serviceability is controlled by admin-defined zones
  (store location + radius in km), checked via the `checkServiceability`
  Cloud Function — never hard-code pincode lists.
- **Firestore/Storage security rules** live only in `firebase/` — never
  hand-edit rules from inside an app folder.
- **Commit style**: Conventional Commits (`feat:`, `fix:`, `chore:`, `docs:`,
  `refactor:`, `test:`). One logical change per commit.
- **Branching**: `feature/<name>` → `develop` → `release/<version>` → `main`.
- Before proposing a commit, run `flutter analyze && flutter test` in every
  app/package you touched and fix any failures first.

## Current phase

Update this section as work progresses, so a new Claude Code session knows
where the project actually stands (the Development Plan's phases are the
reference list):

- [x] Phase 0 — Environment & Repository Foundation (closed with one known
      gap: `main` protection, deferred — see the last item)
  - [x] Repo structure, `.gitignore`, and `CLAUDE.md` pushed to GitHub
  - [x] `flutter doctor` clean for Android and web (iOS builds need macOS —
        no Mac on the dev machine, so iOS is built on a macOS CI runner)
  - [x] Three Firebase projects exist and `firebase/` is initialised against
        the dev project. The project IDs are `gurgalli-mart-dev`,
        `gurgalli-mart-staging`, and `gurgalli-mart-prod` (CLI aliases
        `dev`, `staging`, `prod`). They replaced the business's first three
        projects on 2026-10-15 (see "Renamed" below)
  - [x] `.github/workflows/flutter-ci.yml` added
  - [x] First CI run passes
  - [x] `develop` branch created, pushed, and set as the default branch
  - [ ] `main` is protected (require PR + passing `flutter-ci-result` check)
        — blocked: GitHub does not allow branch protection on a private repo
        on the Free plan (needs GitHub Pro, or a public repo)
- [x] Phase 1 — Shared Package (gurgalli_shared)
  - [x] Package scaffolded; apps import it as
        `package:gurgalli_shared/gurgalli_shared.dart`
  - [x] A model for every collection in the Firestore data model
        (Requirements §12), each with (de)serialization tests
  - [x] Firebase service wrappers: auth, per-collection repositories,
        storage, price resolver, serviceability, notifications
  - [x] Theme and shared widgets (ProductCard, PriceTag,
        AppButton, SectionHeader, CategoryTile) with widget previews
  - [x] Merged to `develop` and tagged `shared-v0.1.0` so Phase 3 onward
        can depend on it
  - Still open: the Dart service wrappers have no tests of their own (the
    functions and rules they call are covered by the emulator tests in
    `firebase/functions/test`)
- [x] Phase 2 — Firebase Backend Core & Cloud Functions (see
      `firebase/README.md` for the data layout the apps rely on)
  - [x] `firestore.rules` and `storage.rules` written, with emulator tests
  - [x] All 6 Cloud Functions written and passing emulator tests for
        customer and wholesaler scenarios
  - [x] `checkServiceability` tested inside, outside, and on the edge of a
        zone's radius
  - [x] Shared package updated to match (v0.2.0: pricing split out of
        `ProductModel` into the admin-only `ProductPricingModel`)
  - [x] Pricing model confirmed with the business owner and implemented
        (see "Pricing model" above)
  - [x] First real store zone created in `gurgalli-mart-dev`
        (`zones/mahesh-nagar`: Mahesh Nagar, Jaipur, 5 km). The store list
        is in `firebase/functions/src/scripts/zones.ts`
  - [x] Firestore database created in `gurgalli-mart-dev` (`asia-south1`,
        permanent) and Firestore rules deployed to it
  - [x] `gurgalli-mart-dev` is on the Blaze plan; Storage bucket created
        (`asia-south1`), Storage rules and all 6 Cloud Functions deployed
        (2026-10-06). Verified live: every callable rejects a signed-out
        caller, and the database rejects signed-out reads
  - Still to verify: a signed-in call from a real app against
    `gurgalli-mart-dev`. Do this first thing in Phase 3
  - Set up on `gurgalli-mart-dev` for Phase 3 (2026-10-06): Phone sign-in is
    enabled, with OTP SMS allowed to India only. The Maps SDK for Android,
    Maps SDK for iOS, and Geocoding APIs are enabled, with an API key named
    "Gurgalli Mart Maps (dev)" (id `gurgalli-mart-maps-dev`) restricted to those three
    APIs. The key is not in the repo: read it from the Google Cloud console
    when configuring an app, and add an Android package + SHA-1 restriction
    to it once the Customer App exists. Each Android app's SHA-1 and SHA-256
    must also be registered in Firebase for phone sign-in to work on a
    device.
  - Stock restore on cancellation and server-side delivery confirmation
    were added later (Phases 6 and 5). There is no payment
    gateway by design in version 1, so `processRefund` refuses orders paid
    online and handles Cash on Delivery only.
- [x] Phase 3 — Customer App MVP (app id `com.gurgallimart.customer`, Dart
      package `gurgalli_customer`; see `Customer App/README.md` for setup,
      test phone numbers, and the two untracked files it needs). Built in
      four slices:
  - [x] Slice 1: app skeleton, Splash, Login, OTP, Set Delivery Location,
        Out of Service Area, placeholder Home. Riverpod for dependencies,
        go_router for navigation, the session state decides which screens
        are reachable
  - [x] Slices 1-2 installed on the owner's Android phone (Redmi Note 9 Pro
        Max, Android 12) on 2026-10-07; the owner tested them by hand and
        reported no problems. Claude has not itself seen the app running
        on a device, so treat on-device behaviour as owner-verified only
  - [x] Slice 2: Home (banners, categories, deals), Categories (rail +
        sub-category chips + grid), product list with filter and sort,
        product detail, a working cart (add/remove, badge) behind
        placeholder Cart/Orders tabs, and a minimal Account tab. Prices
        are fetched in batches and cached per signed-in shopper
  - Sample data only: `gurgalli-mart-dev` holds a made-up catalogue (44
    products, 20 categories, 2 banners, sample checkout fees), defined in
    `firebase/functions/src/scripts/sampleCatalogue.ts`. Every such
    document has `sample: true`. Products have no images. Replace it
    with the real catalogue before launch
  - [x] Slice 3: Cart with a bill, Choose Fulfilment (Home Delivery or
        Pickup Point, with time slots), Checkout (Cash on Delivery only),
        and Order Confirmed. The app sends a bare order and waits for
        `onOrderCreate` to confirm or cancel it; the server also records
        the COD payment and empties the cart
  - Assumed, not confirmed by the owner: slots run 8 AM-10 PM in two-hour
    windows (`settings/checkout`), and the Pickup Point is the store that
    serves the shopper's delivery address
  - [x] Slice 4a: order history, order tracking (status steps, map,
        delivery partner, handover code), rate order, and the Account
        screen with reorder. Tracking shows a partner and their position
        only once the Delivery Boy App (Phase 5) assigns and reports one
  - [x] Slice 4b: search (Home search box, trending searches, results)
        and offers (available coupons, apply at cart, discount on the
        bill). Search is prefix matching on product-name words, kept up
        to date by a seventh Cloud Function, `onProductWrite`. Coupons
        are validated and counted by `onOrderCreate`. The wallet in the
        wireframe is deliberately not built (post-launch, and COD only)
  - [x] Phase 3 exit check (2026-10-07): on the owner's Android phone, against
        `gurgalli-mart-dev`, an order was searched for, added, discounted with
        a coupon, placed with Cash on Delivery, followed live to Delivered,
        and rated. The order's status was moved by hand from the server side,
        because nothing in the apps moves an order past Confirmed until the
        Delivery Boy App and Admin panel exist
  - Not built in the Customer App: wallet, loyalty and referrals (planned
    post-launch), invoice download, in-app support chat, address-search
    suggestions, and opening the right screen when a notification is
    tapped (the phone does receive order updates, since Phase 8)
- [x] Phase 4 — Wholesaler App MVP (app id `com.gurgallimart.wholesaler`, Dart
      package `gurgalli_wholesaler`; see `Wholesaler App/README.md`)
  - [x] The shopping app moved out of `Customer App/` into
        `shared/gurgalli_buyer`, so both buyer apps run the same code with
        their own `BuyerAppConfig`
  - [x] Wholesaler onboarding: Business Details with a document upload,
        Pending Approval (moves on by itself when approved; shows the
        reason and allows resubmission when rejected)
  - [x] Wholesale shopping: per-unit price, minimum order quantity, typed
        quantity on the product page, minimums enforced in the cart, and a
        business account screen. Checkout, orders, and tracking are the
        shared ones
  - [x] Each app turns away the other's accounts: one phone number has one
        account type
  - [x] Phase 4 exit check (2026-10-07): on the owner's Android phone,
        against `gurgalli-mart-dev`, the owner signed up as a wholesaler and
        sent business details with a document; the account was approved
        from the server side and the app moved on by itself; a bulk order
        (10 and 12 units, minimums enforced, wholesale prices) was placed
        with Cash on Delivery and confirmed by `onOrderCreate`. Not tried
        on the device: rejection and resubmission, and one app turning
        away the other's account (both are covered by automated tests)
  - A wholesaler is approved from the Admin panel's Users section
  - "Contact Support" appears only when `settings/support.phone` is set;
    no support number has been provided yet
- [x] Phase 5 — Delivery Boy App MVP (app id `com.gurgallimart.delivery`, Dart
      package `gurgalli_delivery`, shown on the phone as "Gurgalli Partner"; see
      `Delivery Boy App/README.md`)
  - [x] Backend: three more callables, `setPartnerOnline`,
        `updateDeliveryStatus`, and `requestWithdrawal` (ten functions in
        all). A partner holds one order at a time; a rejected order goes to
        the next nearest free partner; an order nobody can take waits until
        a partner goes on duty or finishes. Delivering needs the buyer's
        handover code, marks the cash collected, and credits the partner.
        Deployed to `gurgalli-mart-dev` on 2026-10-07
  - [x] Shared package 0.9.0: delivery, partner, and withdrawal models,
        `DeliveryService`, and the login and OTP screens, which moved here
        from the buyer package so every app signs in the same way
  - [x] The app: sign-in, KYC registration, pending approval, Duty Home,
        incoming order alert, the delivery (pickup checklist, then the
        buyer's code), history, earnings and withdrawal requests, account
  - [x] Phase 5 exit check (2026-10-07): on the owner's Android phone,
        against `gurgalli-mart-dev`, a partner signed in, sent KYC details,
        was approved from the server side and the app moved on by itself,
        and went on duty. An order placed from the Customer App on the same
        phone reached the partner as a push notification and an offer; it
        was accepted (the Customer App then showed the partner), picked up
        (the order became "out for delivery"), and delivered with the code
        shown in the Customer App. A wrong code, a rejected offer, the
        earnings and history screens, and a withdrawal request were tried
        too, and the server records matched each step. Not tried on the
        device: choosing and uploading KYC documents (placeholder documents
        were put on file from the server side, to avoid opening the owner's
        files), a KYC rejection, the offer timing out, Navigate and Call,
        and a partner actually moving
  - A partner is approved from the Admin panel's Delivery Partners section
  - Assumed, not confirmed by the owner: a partner is paid ₹25 per delivery
    plus ₹5 per km from the store (`settings/delivery`), and the cash they
    collect is tracked separately from their earnings rather than deducted
    from them
  - Not built: photo proof of delivery, in-app turn-by-turn directions
    (Navigate opens a maps app), a server-side timeout for an offer nobody
    answers, incentives, paying withdrawals (an admin pays by hand), and
    settling the cash a partner has collected
- [x] Phase 6 — Admin Web Panel MVP (Dart package `gurgalli_admin_web`; the
      panel itself is `shared/gurgalli_admin`; see both READMEs)
  - [x] Backend: four more admin callables, `cancelOrder` (puts stock
        back), `assignDelivery`, `approveDeliveryPartner`, and
        `completePickup` (fourteen functions in all). Deployed to
        `gurgalli-mart-dev` on 2026-10-08
  - [x] The panel: login, Dashboard, Catalogue with the pricing form,
        Categories, Orders, Inventory, Delivery Zones on a map, Delivery
        Partners with KYC review and payouts, Users with wholesaler
        approval, Promotions (coupons), Analytics, Settings
  - [x] Sign-in is email and password, and the account needs the `admin`
        claim. Email sign-in is enabled on `gurgalli-mart-dev`. The owner's
        account (`vishnusainideveloper27@gmail.com`) is an admin and sets
        its password with "Forgot password?". A second admin,
        `dev-admin@gurgallimart.test`, exists for development checks; its
        password is not in the repo
  - [x] Deployed to a Firebase Hosting preview channel,
        now its own Hosting site, https://gurgalli-admin-dev.web.app (see
        `Admin App/Web/README.md`)
  - [x] Phase 6 exit check (2026-10-08), on that deployed panel in a real
        browser against `gurgalli-mart-dev`: signed in as an admin; every
        section showed the live data; a product was added with its pricing
        and deleted; a zone was drawn by tapping the map, saved, and
        removed; a waiting test order was cancelled with a reason and its
        stock came back. Not tried on the deployed panel: approving a
        wholesaler or a partner (nobody was waiting), assigning a partner,
        a refund, a pickup hand-over, uploading a product image, and
        saving Settings. Automated tests cover all of them
  - The pricing form follows the owner's pricing model (one MRP, a retail
    discount, a wholesale price), not the two full price blocks in the
    plan's wording. It works out no price: the catalogue shows what was
    entered, and the server resolves what a buyer pays
  - The zone map uses OpenStreetMap tiles, so the panel needs no Maps key
  - Not built: banner scheduling, push or SMS campaigns, bulk CSV upload,
    admin roles (every admin can do everything), and setting a coupon's
    validity dates. Analytics is worked out in the browser from the most
    recent 200 orders
- [x] Phase 7 — Admin Mobile App (app id `com.gurgallimart.admin`, Dart package
      `gurgalli_admin_mobile`, shown on the phone as "Gurgalli Admin"; see
      `Admin App/Mobile app/README.md`)
  - [x] The app is a thin shell that runs `shared/gurgalli_admin`, the same
        panel as Admin Web. Every section is available, not only the
        on-the-move ones, because the panel already adapts to a phone
  - [x] Phone-size tests of the panel in `shared/gurgalli_admin`
        (`test/phone_test.dart`); they caught dialog headings and dropdowns
        that overflowed a narrow screen, now fixed
  - [x] Phase 7 exit check (2026-10-08): on the owner's Android phone,
        against `gurgalli-mart-dev`, an admin signed in, saw the dashboard
        and the live order, opened it, approved a waiting wholesaler and a
        waiting delivery partner (the server recorded both, with who
        decided), and opened the zone map. Not tried on the device: the
        product form, order actions that change an order, and opening an
        uploaded document
  - iOS has not been built (no Mac); the iOS project is configured
- [x] Phase 8 — Integration Testing, QA & Security Hardening
  - [x] End-to-end order, once from each buyer app (2026-10-08, on the
        owner's Android phone against `gurgalli-mart-dev`, with nothing
        changed by hand in the database): the order was placed with Cash on
        Delivery, the Admin app showed it and marked it packed, the partner
        accepted it, picked it up and delivered it with the code the buyer's
        app showed, and the buyer rated it. In the Wholesaler run the offer
        timed out before it was accepted, so the admin assigned the partner
        from the order ("Assign Partner"), which is what that button is for
  - [x] Zone cases are covered by the emulator tests: just inside, just
        outside, and on the edge of a radius; overlapping zones (the nearest
        store gets the order); and a deactivated zone (new orders to
        addresses only it covers are cancelled)
  - [x] Security: `npm run attack-check` (see `firebase/README.md`) signs in
        to the deployed project as a stranger and as a real customer and
        tries 55 things that must be refused; all are. It found one hole,
        now closed: anyone could create an email account (email sign-in is
        on for the Admin panel) and read the catalogue, zones, coupons and
        settings. The rules now treat an account with neither a phone number
        nor the `admin` claim as signed out
  - [x] Crashlytics and Performance Monitoring are in all four mobile apps
        (`startMonitoring()` in the shared package; nothing is collected
        from a debug build). Release builds of all four were installed on
        the phone and each one starts Crashlytics. Not checked: that reports
        appear in the Firebase console — look there, and before launch
        force one test crash to see it arrive
  - [x] The buyer apps now register the phone for push notifications, so a
        shopper gets the order updates the server was already sending
  - Performance, release builds on the owner's phone: every app cold-starts
    in about 0.6 s (1.5–1.9 s the first time after install). Not measured:
    scroll smoothness and image loading (the sample catalogue has no
    images). Firestore reads per screen are small with the sample data, but
    three kinds of list load everything and will grow with the business: a
    buyer's order history, a partner's delivery history, and the Admin
    panel's users, products, partners and payout lists. Page or limit these
    before the catalogue and order volume are real
  - Fixed on the way: a partner saw a wholesaler as "Customer" with no
    name; the delivery now carries the business name
  - The release builds are signed with the debug key and were built one at
    a time: the dev machine (8 GB) runs out of memory if two Gradle builds,
    or a build and the emulator tests, run together
  - Not done, for Phase 9: App Check, a real release signing key, and the
    same checks against the production project
- Branding (2026-10-09): the owner supplied a launcher icon and splash
  screen for each app, the same bag-and-M logo in a colour per app:
  Customer blue `#1747A6`, Wholesaler purple `#6A2C91`, Delivery Partner
  green `#0F7A4A`, Admin navy `#1B2236`. The artwork is in each app's
  `assets/icon` and `assets/splash`; the Android and iOS icons and splash
  screens are generated from it (`dart run flutter_launcher_icons` and
  `dart run flutter_native_splash:create`, configured in each app's
  `pubspec.yaml`). The screen an app shows while it loads (`BrandSplash`,
  shared package) uses the same colour and logo, so the colour is written
  in two places per app: the pubspec and `AppColors` in the shared package
  (`customerBlue`, `wholesalePurple`, `partnerGreen`, `adminNavy`).
  `BrandLogo` shows the running app's icon. Admin Web uses the Admin
  artwork for its favicon and installable-app icons
- Brand colours inside the apps (2026-10-16, owner's request): each app's
  theme is built from its own logo colour (`AppTheme.forBrand`), and the
  accent is the logo's orange `#F5A524`. Screens never hard-code the brand
  colour: they read it with `context.brand` (`.primary`, `.dark`,
  `.light`), so a shared screen takes the colour of whichever app it is in
- Renamed (2026-10-15, owner's decision): the business is **Gurgalli
  Mart**. The owner wants the old name nowhere, so nothing in the project
  uses it: not the apps' names (Gurgalli Mart, Gurgalli Wholesale, Gurgalli
  Partner, Gurgalli Admin), not the app ids (`com.gurgallimart.*`), the Dart
  packages (`gurgalli_*`), the folders, the documents in `docs/`, or the
  Firebase projects. Firebase project ids can never be renamed, so new
  projects were made (`gurgalli-mart-dev`, `-staging`, `-prod`) and the dev
  project's data, files, user accounts (with their passwords and admin
  claims), sign-in settings, Maps key, rules and functions were moved to
  `gurgalli-mart-dev`. The dev admin is now `dev-admin@gurgallimart.test`.
  Only the dev project is on the Blaze plan. The splash artwork says
  "GURGALLI MART" (redrawn in Poppins Bold over the owner's logo, because the
  supplied files carried the old name). Never reintroduce the old name
- [ ] Phase 9 — Store Release & Production Deploy

## Working with Claude Code in this repo

- Keep each session focused on one folder/phase where possible — e.g. "work
  only inside `shared/gurgalli_shared` for this session" — so generated code
  doesn't drift into an app folder by mistake.
- Reference the Requirements document by section number in prompts, e.g.
  "Build the Product Detail screen per `docs/Gurgalli_Mart_Project_Document.docx`
  section 5.3 and the wireframe in section 19.2, screen 8."
- For Cloud Functions or rules work, run `npm test` in `firebase/functions`
  (unit tests plus the emulator suites) and fix any failures before
  deploying to the `gurgalli-mart-dev` Firebase project.
