import {readFileSync} from "node:fs";
import {resolve} from "node:path";

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
  RulesTestEnvironment,
} from "@firebase/rules-unit-testing";
import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
} from "firebase/firestore";
import {getBytes, ref, uploadBytes} from "firebase/storage";
import {afterAll, beforeAll, beforeEach, describe, it} from "vitest";

import {PROJECT_ID} from "./helpers";

const rulesFile = (name: string): string =>
  readFileSync(resolve(__dirname, "../../..", name), "utf8");

const PRICE_FIELDS = {purchasePrice: 160, mrp: 250, discountValue: 15, wholesalePrice: 180};

let env: RulesTestEnvironment;

beforeAll(async () => {
  env = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {rules: rulesFile("firestore.rules")},
    storage: {rules: rulesFile("storage.rules")},
  });
});

afterAll(async () => {
  await env.cleanup();
});

beforeEach(async () => {
  await env.clearFirestore();
  await env.clearStorage();
});

const signedOut = () => env.unauthenticatedContext().firestore();
const asUser = (uid: string, phone = "+919000000001") =>
  env.authenticatedContext(uid, {phone_number: phone}).firestore();
const asAdmin = () => env.authenticatedContext("admin", {admin: true}).firestore();

/** Arranges data with security rules switched off. */
async function arrange(
  write: (db: ReturnType<typeof asAdmin>) => Promise<unknown>,
): Promise<void> {
  await env.withSecurityRulesDisabled(async (context) => {
    await write(context.firestore());
  });
}

describe("users", () => {
  const customer = {
    phone: "+919000000001",
    name: "Asha",
    accountType: "customer",
    wholesaleApprovalStatus: null,
    businessDocUrl: null,
    addresses: [],
  };

  it("lets a user create their own customer profile", async () => {
    await assertSucceeds(setDoc(doc(asUser("alice"), "users/alice"), customer));
  });

  it("lets a wholesaler sign up only as pending", async () => {
    const wholesaler = {...customer, accountType: "wholesaler"};
    await assertSucceeds(
      setDoc(doc(asUser("w1"), "users/w1"), {...wholesaler, wholesaleApprovalStatus: "pending"}),
    );
    await assertFails(
      setDoc(doc(asUser("w2"), "users/w2"), {...wholesaler, wholesaleApprovalStatus: "approved"}),
    );
    await assertFails(setDoc(doc(asUser("w3"), "users/w3"), wholesaler));
  });

  it("rejects a profile for someone else, a spoofed phone, or extra fields", async () => {
    await assertFails(setDoc(doc(asUser("alice"), "users/bob"), customer));
    await assertFails(
      setDoc(doc(asUser("alice"), "users/alice"), {...customer, phone: "+919999999999"}),
    );
    await assertFails(
      setDoc(doc(asUser("alice"), "users/alice"), {...customer, admin: true}),
    );
    await assertFails(
      setDoc(doc(asUser("alice"), "users/alice"), {...customer, accountType: "admin"}),
    );
  });

  it("lets a user edit their name and addresses but not their account type or approval", async () => {
    await arrange((db) =>
      setDoc(doc(db, "users/w1"), {
        ...customer,
        accountType: "wholesaler",
        wholesaleApprovalStatus: "pending",
      }),
    );
    const own = doc(asUser("w1"), "users/w1");

    await assertSucceeds(updateDoc(own, {name: "New name", addresses: [{id: "a1"}]}));
    await assertSucceeds(updateDoc(own, {fcmTokens: ["token"]}));
    await assertFails(updateDoc(own, {wholesaleApprovalStatus: "approved"}));
    await assertFails(updateDoc(own, {accountType: "customer"}));
    await assertFails(updateDoc(own, {phone: "+919999999999"}));
  });

  it("lets a wholesaler fill in their business details", async () => {
    await arrange((db) =>
      setDoc(doc(db, "users/w1"), {
        ...customer,
        accountType: "wholesaler",
        wholesaleApprovalStatus: "pending",
      }),
    );
    await assertSucceeds(
      updateDoc(doc(asUser("w1"), "users/w1"), {
        businessName: "Sharma Kirana Store",
        gstin: "08ABCDE1234F1Z5",
        businessAddress: "12 Shanti Path, Jaipur",
        businessDocUrl: "https://example.com/licence.pdf",
      }),
    );
    await assertFails(
      updateDoc(doc(asUser("w2"), "users/w1"), {businessName: "Someone else"}),
    );
  });

  it("lets a rejected wholesaler resubmit, which makes them pending again", async () => {
    const wholesaler = (status: string) => ({
      ...customer,
      accountType: "wholesaler",
      wholesaleApprovalStatus: status,
    });
    await arrange((db) => setDoc(doc(db, "users/w1"), wholesaler("rejected")));
    const own = doc(asUser("w1"), "users/w1");

    await assertFails(updateDoc(own, {wholesaleApprovalStatus: "approved"}));
    await assertSucceeds(
      updateDoc(own, {
        businessDocUrl: "https://example.com/clearer.pdf",
        wholesaleApprovalStatus: "pending",
      }),
    );
    // Once pending again, the status is out of their hands.
    await assertFails(updateDoc(own, {wholesaleApprovalStatus: "approved"}));
    await assertFails(updateDoc(own, {wholesaleApprovalStatus: "rejected"}));
  });

  it("does not let an approved or pending wholesaler, or a customer, touch the status", async () => {
    await arrange(async (db) => {
      await setDoc(doc(db, "users/ok"), {
        ...customer,
        accountType: "wholesaler",
        wholesaleApprovalStatus: "approved",
      });
      await setDoc(doc(db, "users/alice"), customer);
    });
    await assertFails(
      updateDoc(doc(asUser("ok"), "users/ok"), {wholesaleApprovalStatus: "pending"}),
    );
    await assertFails(
      updateDoc(doc(asUser("alice"), "users/alice"), {wholesaleApprovalStatus: "pending"}),
    );
  });

  it("keeps profiles private to their owner and admins", async () => {
    await arrange((db) => setDoc(doc(db, "users/alice"), customer));

    await assertSucceeds(getDoc(doc(asUser("alice"), "users/alice")));
    await assertSucceeds(getDoc(doc(asAdmin(), "users/alice")));
    await assertFails(getDoc(doc(asUser("bob"), "users/alice")));
    await assertFails(getDoc(doc(signedOut(), "users/alice")));
    await assertFails(getDocs(collection(asUser("bob"), "users")));
  });
});

describe("products and pricing", () => {
  const product = {name: "Atta", category: "grocery", images: [], stock: 40};

  beforeEach(async () => {
    await arrange(async (db) => {
      await setDoc(doc(db, "products/p1"), product);
      await setDoc(doc(db, "products/p1/private/pricing"), PRICE_FIELDS);
    });
  });

  it("lets signed-in users read the catalogue, and nobody signed out", async () => {
    await assertSucceeds(getDoc(doc(asUser("alice"), "products/p1")));
    await assertSucceeds(getDocs(collection(asUser("alice"), "products")));
    await assertFails(getDoc(doc(signedOut(), "products/p1")));
  });

  it("hides the raw pricing, including the purchase price, from every buyer", async () => {
    await assertFails(getDoc(doc(asUser("alice"), "products/p1/private/pricing")));
    await assertFails(getDocs(collection(asUser("alice"), "products/p1/private")));
    await assertFails(getDoc(doc(signedOut(), "products/p1/private/pricing")));
  });

  it("stops a buyer changing a product, its stock, or its pricing", async () => {
    await assertFails(updateDoc(doc(asUser("alice"), "products/p1"), {stock: 999}));
    await assertFails(setDoc(doc(asUser("alice"), "products/p2"), product));
    await assertFails(
      setDoc(doc(asUser("alice"), "products/p1/private/pricing"), {...PRICE_FIELDS, wholesalePrice: 1}),
    );
    await assertFails(deleteDoc(doc(asUser("alice"), "products/p1")));
  });

  it("lets an admin manage products and read and write pricing", async () => {
    await assertSucceeds(setDoc(doc(asAdmin(), "products/p2"), product));
    await assertSucceeds(updateDoc(doc(asAdmin(), "products/p1"), {stock: 10}));
    await assertSucceeds(getDoc(doc(asAdmin(), "products/p1/private/pricing")));
    await assertSucceeds(
      setDoc(doc(asAdmin(), "products/p2/private/pricing"), PRICE_FIELDS),
    );
  });

  it("refuses price fields on the public product document, even from an admin", async () => {
    await assertFails(setDoc(doc(asAdmin(), "products/p3"), {...product, ...PRICE_FIELDS}));
    await assertFails(updateDoc(doc(asAdmin(), "products/p1"), {wholesalePrice: 200}));
    await assertFails(updateDoc(doc(asAdmin(), "products/p1"), {purchasePrice: 160}));
  });
});

describe("catalogue and configuration", () => {
  const zone = {name: "Zone", storeId: "s1", centerLat: 26.85, centerLng: 75.82, radiusKm: 3, active: true};

  it("lets signed-in users read zones, categories, coupons, and settings", async () => {
    for (const path of ["zones/z1", "categories/c1", "banners/b1", "coupons/k1", "settings/checkout"]) {
      await assertSucceeds(getDoc(doc(asUser("alice"), path)));
      await assertFails(getDoc(doc(signedOut(), path)));
    }
  });

  it("stops a customer creating, resizing, or deleting a zone", async () => {
    await arrange((db) => setDoc(doc(db, "zones/z1"), zone));

    await assertFails(setDoc(doc(asUser("alice"), "zones/z2"), zone));
    await assertFails(updateDoc(doc(asUser("alice"), "zones/z1"), {radiusKm: 500}));
    await assertFails(deleteDoc(doc(asUser("alice"), "zones/z1")));
  });

  it("lets an admin manage zones", async () => {
    await assertSucceeds(setDoc(doc(asAdmin(), "zones/z1"), zone));
    await assertSucceeds(updateDoc(doc(asAdmin(), "zones/z1"), {radiusKm: 5, active: false}));
  });

  it("stops a customer writing categories, coupons, or settings", async () => {
    await assertFails(setDoc(doc(asUser("alice"), "categories/c1"), {name: "x"}));
    await assertFails(setDoc(doc(asUser("alice"), "banners/b1"), {title: "Free stuff"}));
    await assertSucceeds(setDoc(doc(asAdmin(), "banners/b1"), {title: "Offer", active: true}));
    await assertFails(setDoc(doc(asUser("alice"), "coupons/k1"), {code: "FREE", value: 100}));
    await assertFails(setDoc(doc(asUser("alice"), "settings/checkout"), {deliveryFee: 0}));
    await assertSucceeds(setDoc(doc(asAdmin(), "settings/checkout"), {deliveryFee: 25}));
  });
});

describe("launch interest", () => {
  const request = (uid: string) => ({
    userId: uid,
    phone: "+919000000001",
    lat: 26.99,
    lng: 75.85,
    createdAt: serverTimestamp(),
  });

  it("lets a buyer ask to be notified, for themselves only", async () => {
    await assertSucceeds(setDoc(doc(asUser("alice"), "launchInterest/r1"), request("alice")));
    await assertFails(setDoc(doc(asUser("alice"), "launchInterest/r2"), request("bob")));
    await assertFails(setDoc(doc(signedOut(), "launchInterest/r3"), request("alice")));
    await assertFails(
      setDoc(doc(asUser("alice"), "launchInterest/r4"), {...request("alice"), lat: "26.99"}),
    );
    await assertFails(
      setDoc(doc(asUser("alice"), "launchInterest/r5"), {...request("alice"), priority: true}),
    );
  });

  it("keeps requests readable by admins only, and unchangeable", async () => {
    await arrange((db) =>
      setDoc(doc(db, "launchInterest/r1"), {userId: "alice", lat: 26.99, lng: 75.85}),
    );
    await assertSucceeds(getDoc(doc(asAdmin(), "launchInterest/r1")));
    await assertFails(getDoc(doc(asUser("alice"), "launchInterest/r1")));
    await assertFails(getDocs(collection(asUser("bob"), "launchInterest")));
    await assertFails(updateDoc(doc(asUser("alice"), "launchInterest/r1"), {lat: 0}));
    await assertFails(deleteDoc(doc(asUser("alice"), "launchInterest/r1")));
  });
});

describe("carts", () => {
  const cart = {items: [{productId: "p1", qty: 2}], updatedAt: null};

  it("lets a user read and write only their own cart", async () => {
    await assertSucceeds(setDoc(doc(asUser("alice"), "carts/alice"), cart));
    await assertSucceeds(getDoc(doc(asUser("alice"), "carts/alice")));
    await assertFails(getDoc(doc(asUser("bob"), "carts/alice")));
    await assertFails(setDoc(doc(asUser("bob"), "carts/alice"), cart));
    await assertFails(getDoc(doc(signedOut(), "carts/alice")));
  });

  it("rejects a cart with unexpected fields", async () => {
    await assertFails(setDoc(doc(asUser("alice"), "carts/alice"), {...cart, total: 1}));
    await assertFails(setDoc(doc(asUser("alice"), "carts/alice"), {items: "p1"}));
  });
});

describe("orders", () => {
  const newOrder = (uid: string) => ({
    userId: uid,
    items: [{productId: "p1", qty: 2}],
    status: "placed",
    fulfilmentType: "homeDelivery",
    address: {lat: 26.85, lng: 75.82},
    createdAt: serverTimestamp(),
  });
  const confirmed = {
    userId: "alice",
    status: "confirmed",
    deliveryPartnerId: "partner1",
    totals: {grandTotal: 421},
  };

  it("lets a buyer place a bare order for themselves", async () => {
    await assertSucceeds(setDoc(doc(asUser("alice"), "orders/o1"), newOrder("alice")));
  });

  it("accepts a pickup order with a slot, paid by cash on delivery", async () => {
    await assertSucceeds(
      setDoc(doc(asUser("alice"), "orders/o1"), {
        ...newOrder("alice"),
        fulfilmentType: "pickupPoint",
        address: null,
        pickupZoneId: "z1",
        slot: {start: new Date(), end: new Date()},
        paymentMethod: "cod",
      }),
    );
  });

  it("accepts a coupon code as text only; the discount is the server's job", async () => {
    await assertSucceeds(
      setDoc(doc(asUser("alice"), "orders/o1"), {...newOrder("alice"), couponCode: "WELCOME50"}),
    );
    await assertFails(
      setDoc(doc(asUser("alice"), "orders/o2"), {...newOrder("alice"), couponCode: 50}),
    );
    await assertFails(
      setDoc(doc(asUser("alice"), "orders/o3"), {...newOrder("alice"), discount: 50}),
    );
  });

  it("stops a buyer changing a coupon's value or usage count", async () => {
    await arrange((db) =>
      setDoc(doc(db, "coupons/k1"), {code: "WELCOME50", type: "fixed", value: 50, usedCount: 0}),
    );
    await assertSucceeds(getDoc(doc(asUser("alice"), "coupons/k1")));
    await assertFails(updateDoc(doc(asUser("alice"), "coupons/k1"), {value: 5000}));
    await assertFails(updateDoc(doc(asUser("alice"), "coupons/k1"), {usedCount: 0}));
  });

  it("refuses any payment method other than cash on delivery", async () => {
    await assertFails(
      setDoc(doc(asUser("alice"), "orders/o1"), {...newOrder("alice"), paymentMethod: "upi"}),
    );
    await assertFails(
      setDoc(doc(asUser("alice"), "orders/o2"), {...newOrder("alice"), paymentId: "paid"}),
    );
  });

  it("stops a buyer setting their own total, account type, or status", async () => {
    const orders = asUser("alice");
    await assertFails(
      setDoc(doc(orders, "orders/o1"), {...newOrder("alice"), totals: {grandTotal: 1}}),
    );
    await assertFails(
      setDoc(doc(orders, "orders/o2"), {...newOrder("alice"), accountTypeAtOrder: "wholesaler"}),
    );
    await assertFails(
      setDoc(doc(orders, "orders/o3"), {...newOrder("alice"), status: "confirmed"}),
    );
    await assertFails(
      setDoc(doc(orders, "orders/o4"), {...newOrder("alice"), items: []}),
    );
  });

  it("stops a buyer placing an order as someone else", async () => {
    await assertFails(setDoc(doc(asUser("bob"), "orders/o1"), newOrder("alice")));
    await assertFails(setDoc(doc(signedOut(), "orders/o1"), newOrder("alice")));
  });

  it("stops a buyer editing or deleting an order after placing it", async () => {
    await arrange((db) => setDoc(doc(db, "orders/o1"), confirmed));
    const own = doc(asUser("alice"), "orders/o1");

    await assertFails(updateDoc(own, {"totals.grandTotal": 1}));
    await assertFails(updateDoc(own, {status: "delivered"}));
    await assertFails(deleteDoc(own));
  });

  it("shows an order only to its buyer, its delivery partner, and admins", async () => {
    await arrange((db) => setDoc(doc(db, "orders/o1"), confirmed));

    await assertSucceeds(getDoc(doc(asUser("alice"), "orders/o1")));
    await assertSucceeds(getDoc(doc(asUser("partner1"), "orders/o1")));
    await assertSucceeds(getDoc(doc(asAdmin(), "orders/o1")));
    await assertFails(getDoc(doc(asUser("bob"), "orders/o1")));
    await assertSucceeds(
      getDocs(query(collection(asUser("alice"), "orders"), where("userId", "==", "alice"))),
    );
    await assertFails(getDocs(collection(asUser("bob"), "orders")));
    await assertFails(
      getDocs(query(collection(asUser("bob"), "orders"), where("userId", "==", "alice"))),
    );
  });

  describe("rating", () => {
    const delivered = {userId: "alice", status: "delivered", totals: {grandTotal: 421}};
    const rating = (stars: unknown, extra = {}) => ({
      rating: {stars, comment: "Quick delivery", ratedAt: serverTimestamp(), ...extra},
    });

    it("lets the buyer rate a delivered order once", async () => {
      await arrange((db) => setDoc(doc(db, "orders/o1"), delivered));
      const own = doc(asUser("alice"), "orders/o1");

      await assertSucceeds(updateDoc(own, rating(5)));
      await assertFails(updateDoc(own, rating(1)));
    });

    it("refuses a rating on an order that is not delivered yet", async () => {
      await arrange((db) => setDoc(doc(db, "orders/o1"), {...delivered, status: "outForDelivery"}));
      await assertFails(updateDoc(doc(asUser("alice"), "orders/o1"), rating(5)));
    });

    it("refuses a rating from anyone but the buyer", async () => {
      await arrange((db) => setDoc(doc(db, "orders/o1"), {...delivered, deliveryPartnerId: "partner1"}));
      await assertFails(updateDoc(doc(asUser("bob"), "orders/o1"), rating(1)));
      await assertFails(updateDoc(doc(asUser("partner1"), "orders/o1"), rating(5)));
    });

    it("refuses out-of-range stars, extra fields, and a backdated time", async () => {
      await arrange((db) => setDoc(doc(db, "orders/o1"), delivered));
      const own = doc(asUser("alice"), "orders/o1");

      await assertFails(updateDoc(own, rating(0)));
      await assertFails(updateDoc(own, rating(6)));
      await assertFails(updateDoc(own, rating(4.5)));
      await assertFails(updateDoc(own, rating("5")));
      await assertFails(updateDoc(own, rating(5, {refund: true})));
      await assertFails(updateDoc(own, rating(5, {ratedAt: new Date(2020, 0, 1)})));
      await assertFails(updateDoc(own, rating(5, {comment: "x".repeat(501)})));
    });

    it("does not let a rating smuggle in another change", async () => {
      await arrange((db) => setDoc(doc(db, "orders/o1"), delivered));
      await assertFails(
        updateDoc(doc(asUser("alice"), "orders/o1"), {...rating(5), status: "refunded"}),
      );
      await assertFails(
        updateDoc(doc(asUser("alice"), "orders/o1"), {...rating(5), "totals.grandTotal": 1}),
      );
    });
  });

  it("lets an admin update an order", async () => {
    await arrange((db) => setDoc(doc(db, "orders/o1"), confirmed));
    await assertSucceeds(updateDoc(doc(asAdmin(), "orders/o1"), {status: "packed"}));
  });

  it("shows the handover code to the buyer but not to the delivery partner", async () => {
    await arrange(async (db) => {
      await setDoc(doc(db, "orders/o1"), confirmed);
      await setDoc(doc(db, "orders/o1/private/delivery"), {otp: "4821"});
    });

    await assertSucceeds(getDoc(doc(asUser("alice"), "orders/o1/private/delivery")));
    await assertFails(getDoc(doc(asUser("partner1"), "orders/o1/private/delivery")));
    await assertFails(getDoc(doc(asUser("bob"), "orders/o1/private/delivery")));
    await assertFails(
      setDoc(doc(asUser("alice"), "orders/o1/private/delivery"), {otp: "0000"}),
    );
  });
});

describe("payments", () => {
  it("is read-only for its buyer and closed to everyone else", async () => {
    await arrange((db) =>
      setDoc(doc(db, "payments/pay1"), {orderId: "o1", userId: "alice", status: "success"}),
    );

    await assertSucceeds(getDoc(doc(asUser("alice"), "payments/pay1")));
    await assertFails(getDoc(doc(asUser("bob"), "payments/pay1")));
    await assertFails(updateDoc(doc(asUser("alice"), "payments/pay1"), {status: "refunded"}));
    await assertFails(setDoc(doc(asUser("alice"), "payments/pay2"), {status: "success"}));
    await assertFails(updateDoc(doc(asAdmin(), "payments/pay1"), {status: "refunded"}));
  });
});

describe("delivery partners and deliveries", () => {
  const partnerPhone = "+919000000010";
  const profile = {name: "Ravi", phone: partnerPhone, kycStatus: "pending", vehicleType: "bike"};

  it("lets a partner register as pending only", async () => {
    await assertSucceeds(
      setDoc(doc(asUser("partner1", partnerPhone), "deliveryPartners/partner1"), profile),
    );
    await assertFails(
      setDoc(doc(asUser("partner2", partnerPhone), "deliveryPartners/partner2"), {
        ...profile,
        kycStatus: "approved",
      }),
    );
    await assertFails(
      setDoc(doc(asUser("partner3", partnerPhone), "deliveryPartners/other"), profile),
    );
  });

  it("registers a partner off duty", async () => {
    await assertFails(
      setDoc(doc(asUser("partner1", partnerPhone), "deliveryPartners/partner1"), {
        ...profile,
        isOnline: true,
      }),
    );
    await assertFails(
      setDoc(doc(asUser("partner1", partnerPhone), "deliveryPartners/partner1"), {
        ...profile,
        balance: 5000,
      }),
    );
    await assertSucceeds(
      setDoc(doc(asUser("partner1", partnerPhone), "deliveryPartners/partner1"), {
        ...profile,
        isOnline: false,
        vehicleNumber: "RJ14 AB 1234",
        kycDocs: {idProofUrl: "https://example.com/id.png"},
        bank: {accountHolder: "Ravi", accountNumber: "123", ifsc: "SBIN0001234"},
      }),
    );
  });

  it("lets a partner send KYC details, but not approve them or go on duty", async () => {
    await arrange((db) => setDoc(doc(db, "deliveryPartners/partner1"), profile));
    const own = doc(asUser("partner1", partnerPhone), "deliveryPartners/partner1");

    await assertSucceeds(
      updateDoc(own, {
        name: "Ravi Kumar",
        vehicleType: "scooter",
        kycDocs: {idProofUrl: "https://example.com/id.png"},
        bank: {accountHolder: "Ravi", accountNumber: "123", ifsc: "SBIN0001234"},
      }),
    );
    await assertFails(updateDoc(own, {kycStatus: "approved"}));
    await assertFails(updateDoc(own, {isOnline: true}));
    await assertFails(getDoc(doc(asUser("alice"), "deliveryPartners/partner1")));
    await assertSucceeds(
      updateDoc(doc(asAdmin(), "deliveryPartners/partner1"), {kycStatus: "approved"}),
    );
  });

  it("freezes an approved partner's details, leaving location and device tokens", async () => {
    await arrange((db) =>
      setDoc(doc(db, "deliveryPartners/partner1"), {
        ...profile,
        kycStatus: "approved",
        balance: 100,
        cashInHand: 0,
      }),
    );
    const own = doc(asUser("partner1", partnerPhone), "deliveryPartners/partner1");

    await assertSucceeds(updateDoc(own, {currentLocation: {lat: 26.9, lng: 75.8}}));
    await assertSucceeds(updateDoc(own, {fcmTokens: ["token-1"]}));
    await assertFails(updateDoc(own, {bank: {accountNumber: "999"}}));
    await assertFails(updateDoc(own, {name: "Someone Else"}));
    await assertFails(updateDoc(own, {isOnline: true}));
    await assertFails(updateDoc(own, {balance: 5000}));
    await assertFails(updateDoc(own, {cashInHand: -1, fcmTokens: ["token-2"]}));
    await assertFails(updateDoc(own, {activeDeliveryId: "d9"}));
  });

  it("lets a rejected partner send their details again, which returns them to pending", async () => {
    await arrange((db) =>
      setDoc(doc(db, "deliveryPartners/partner1"), {...profile, kycStatus: "rejected"}),
    );
    const own = doc(asUser("partner1", partnerPhone), "deliveryPartners/partner1");

    await assertFails(updateDoc(own, {kycStatus: "approved"}));
    await assertSucceeds(
      updateDoc(own, {
        kycStatus: "pending",
        kycDocs: {idProofUrl: "https://example.com/id2.png"},
      }),
    );
    await assertFails(updateDoc(own, {kycStatus: "rejected"}));
  });

  it("lets the assigned partner report their location, and nothing else", async () => {
    await arrange((db) =>
      setDoc(doc(db, "deliveries/d1"), {
        orderId: "o1",
        partnerId: "partner1",
        userId: "alice",
        status: "assigned",
        earning: 35,
      }),
    );
    const own = doc(asUser("partner1", partnerPhone), "deliveries/d1");

    await assertSucceeds(updateDoc(own, {currentLocation: {lat: 26.9, lng: 75.8}}));
    await assertFails(updateDoc(own, {status: "accepted"}));
    await assertFails(updateDoc(own, {status: "delivered"}));
    await assertFails(updateDoc(own, {earning: 3500}));
    await assertFails(updateDoc(own, {partnerId: "partner2"}));
    await assertFails(updateDoc(own, {orderId: "o2"}));
    await assertFails(
      setDoc(doc(asUser("partner1", partnerPhone), "deliveries/d2"), {
        orderId: "o1",
        partnerId: "partner1",
        status: "assigned",
      }),
    );
  });

  it("shows a payout request to its partner and admins, who alone can settle it", async () => {
    await arrange((db) =>
      setDoc(doc(db, "withdrawals/w1"), {partnerId: "partner1", amount: 300, status: "requested"}),
    );

    await assertSucceeds(getDoc(doc(asUser("partner1"), "withdrawals/w1")));
    await assertFails(getDoc(doc(asUser("partner2"), "withdrawals/w1")));
    await assertFails(updateDoc(doc(asUser("partner1"), "withdrawals/w1"), {status: "paid"}));
    await assertFails(
      setDoc(doc(asUser("partner1"), "withdrawals/w2"), {
        partnerId: "partner1",
        amount: 99999,
        status: "requested",
      }),
    );
    await assertSucceeds(updateDoc(doc(asAdmin(), "withdrawals/w1"), {status: "paid"}));
  });

  it("shows a delivery to its partner and buyer only", async () => {
    await arrange((db) =>
      setDoc(doc(db, "deliveries/d1"), {
        orderId: "o1",
        partnerId: "partner1",
        userId: "alice",
        status: "assigned",
      }),
    );

    await assertSucceeds(getDoc(doc(asUser("partner1"), "deliveries/d1")));
    await assertSucceeds(getDoc(doc(asUser("alice"), "deliveries/d1")));
    await assertFails(getDoc(doc(asUser("bob"), "deliveries/d1")));
    await assertFails(updateDoc(doc(asUser("partner2"), "deliveries/d1"), {status: "accepted"}));
    await assertFails(updateDoc(doc(asUser("alice"), "deliveries/d1"), {status: "accepted"}));
  });
});

describe("an email account that is not an admin", () => {
  // Email sign-up is open to anyone, because the Admin panel signs in by
  // email. Such an account is signed in to Firebase but is no app user.
  const asStranger = () =>
    env.authenticatedContext("stranger", {email: "stranger@example.com"}).firestore();

  beforeEach(() =>
    arrange(async (db) => {
      await setDoc(doc(db, "products/p1"), {name: "Atta", stock: 40});
      await setDoc(doc(db, "zones/z1"), {name: "Zone", radiusKm: 3, active: true});
      await setDoc(doc(db, "coupons/k1"), {code: "WELCOME50", value: 50});
      await setDoc(doc(db, "settings/checkout"), {deliveryFee: 25});
      await setDoc(doc(db, "categories/c1"), {name: "Grocery"});
      await setDoc(doc(db, "banners/b1"), {title: "Sale", active: true});
    }),
  );

  it("cannot read the catalogue, zones, coupons, or settings", async () => {
    for (const path of [
      "products/p1",
      "zones/z1",
      "coupons/k1",
      "settings/checkout",
      "categories/c1",
      "banners/b1",
    ]) {
      await assertFails(getDoc(doc(asStranger(), path)));
      await assertSucceeds(getDoc(doc(asUser("alice"), path)));
    }
    await assertFails(getDocs(collection(asStranger(), "products")));
  });

  it("cannot give itself a buyer or partner account, a cart, or an order", async () => {
    await assertFails(
      setDoc(doc(asStranger(), "users/stranger"), {
        phone: "+919000000009",
        accountType: "customer",
      }),
    );
    await assertFails(
      setDoc(doc(asStranger(), "deliveryPartners/stranger"), {
        name: "X",
        phone: "+919000000009",
        kycStatus: "pending",
      }),
    );
    await assertFails(
      setDoc(doc(asStranger(), "carts/stranger"), {items: [], updatedAt: serverTimestamp()}),
    );
    await assertFails(
      setDoc(doc(asStranger(), "orders/o9"), {
        userId: "stranger",
        items: [{productId: "p1", qty: 1}],
        status: "placed",
        fulfilmentType: "homeDelivery",
        createdAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(asStranger(), "launchInterest/l1"), {
        userId: "stranger",
        phone: "",
        lat: 26.9,
        lng: 75.8,
        createdAt: serverTimestamp(),
      }),
    );
  });

  it("is let in once it carries the admin claim", async () => {
    const admin = env
      .authenticatedContext("owner", {email: "owner@example.com", admin: true})
      .firestore();
    await assertSucceeds(getDoc(doc(admin, "products/p1")));
    await assertSucceeds(setDoc(doc(admin, "zones/z2"), {name: "New", radiusKm: 2}));
  });
});

describe("everything else", () => {
  it("is denied by default, including the emulator push outbox", async () => {
    await assertFails(getDoc(doc(asUser("alice"), "anything/else")));
    await assertFails(setDoc(doc(asUser("alice"), "_emulatorPushOutbox/x"), {a: 1}));
    await assertFails(setDoc(doc(asAdmin(), "anything/else"), {a: 1}));
  });
});

describe("storage", () => {
  const storageAs = (uid: string, claims: object = {phone_number: "+919000000001"}) =>
    env.authenticatedContext(uid, claims).storage();
  const pdf = new Uint8Array([37, 80, 68, 70]);
  const upload = (
    storage: ReturnType<typeof storageAs>,
    path: string,
    contentType: string,
  ) => uploadBytes(ref(storage, path), pdf, {contentType});

  it("lets a wholesaler upload and read only their own business documents", async () => {
    const path = "users/w1/business-docs/licence.pdf";
    await assertSucceeds(upload(storageAs("w1"), path, "application/pdf"));
    await assertSucceeds(getBytes(ref(storageAs("w1"), path)));
    await assertSucceeds(getBytes(ref(storageAs("admin", {admin: true}), path)));
    await assertFails(getBytes(ref(storageAs("w2"), path)));
    await assertFails(upload(storageAs("w2"), path, "application/pdf"));
    await assertFails(getBytes(ref(env.unauthenticatedContext().storage(), path)));
  });

  it("rejects a document that is not an image or a PDF", async () => {
    await assertFails(
      upload(storageAs("w1"), "users/w1/business-docs/run.exe", "application/x-msdownload"),
    );
  });

  it("lets only admins upload catalogue images", async () => {
    await assertFails(upload(storageAs("alice"), "products/p1/a.png", "image/png"));
    await assertSucceeds(
      upload(storageAs("admin", {admin: true}), "products/p1/a.png", "image/png"),
    );
    await assertFails(
      upload(storageAs("admin", {admin: true}), "products/p1/a.pdf", "application/pdf"),
    );
    await assertSucceeds(getBytes(ref(storageAs("alice"), "products/p1/a.png")));
  });

  it("keeps a delivery partner's KYC documents private", async () => {
    const path = "deliveryPartners/partner1/kyc/id.png";
    await assertSucceeds(upload(storageAs("partner1"), path, "image/png"));
    await assertFails(getBytes(ref(storageAs("alice"), path)));
    await assertFails(upload(storageAs("alice"), path, "image/png"));
  });

  it("denies every other path", async () => {
    await assertFails(upload(storageAs("alice"), "misc/file.png", "image/png"));
  });
});
