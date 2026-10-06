import {afterAll, beforeAll, beforeEach, describe, expect, it} from "vitest";

import {
  adminDb,
  Caller,
  callerFor,
  clearFirestore,
  northOfStore,
  PRICING,
  RETAIL_PRICE,
  seedBackend,
  STORE,
  USERS,
  waitFor,
  WHOLESALE_PRICE,
} from "./helpers";

let anonymous: Caller;
let customer: Caller;
let approvedWholesaler: Caller;
let pendingWholesaler: Caller;
let stranger: Caller;
let admin: Caller;

beforeAll(async () => {
  anonymous = await callerFor();
  customer = await callerFor(USERS.customer);
  approvedWholesaler = await callerFor(USERS.approvedWholesaler);
  pendingWholesaler = await callerFor(USERS.pendingWholesaler);
  stranger = await callerFor("no-user-document");
  admin = await callerFor(USERS.admin, {admin: true});
});

afterAll(async () => {
  await Promise.all(
    [anonymous, customer, approvedWholesaler, pendingWholesaler, stranger, admin]
      .map((caller) => caller.close()),
  );
});

beforeEach(async () => {
  await clearFirestore();
  await seedBackend();
});

const code = (expected: string) =>
  expect.objectContaining({code: `functions/${expected}`});

describe("resolveProductPrice", () => {
  it("gives a customer the retail price, with nothing else in the response", async () => {
    const price = await customer.call("resolveProductPrice", {productId: "p1"});
    expect(price).toEqual({mrp: 250, finalPrice: RETAIL_PRICE, minQty: null});
  });

  it("gives an approved wholesaler the wholesale price and minimum quantity, never the purchase price", async () => {
    const price = await approvedWholesaler.call("resolveProductPrice", {
      productId: "p1",
    });
    expect(price).toEqual({mrp: 250, finalPrice: WHOLESALE_PRICE, minQty: 12});
  });

  it("refuses a wholesaler who is not approved yet", async () => {
    await expect(
      pendingWholesaler.call("resolveProductPrice", {productId: "p1"}),
    ).rejects.toEqual(code("permission-denied"));
  });

  it("refuses a signed-out caller", async () => {
    await expect(
      anonymous.call("resolveProductPrice", {productId: "p1"}),
    ).rejects.toEqual(code("unauthenticated"));
  });

  it("refuses a signed-in caller with no user document", async () => {
    await expect(
      stranger.call("resolveProductPrice", {productId: "p1"}),
    ).rejects.toEqual(code("failed-precondition"));
  });

  it("ignores an account type sent by the client", async () => {
    const price = await customer.call("resolveProductPrice", {
      productId: "p1",
      accountType: "wholesaler",
    });
    expect(price).toEqual({mrp: 250, finalPrice: RETAIL_PRICE, minQty: null});
  });

  it("reports an unknown product", async () => {
    await expect(
      customer.call("resolveProductPrice", {productId: "missing"}),
    ).rejects.toEqual(code("not-found"));
  });

  it("resolves a batch and leaves unknown products out", async () => {
    await adminDb.doc("products/p2/private/pricing").set({
      ...PRICING,
      mrp: 40,
      discountType: "fixed",
      discountValue: 4,
    });
    const result = await customer.call("resolveProductPrice", {
      productIds: ["p1", "p2", "missing"],
    });
    expect(result).toEqual({
      prices: {
        p1: {mrp: 250, finalPrice: RETAIL_PRICE, minQty: null},
        p2: {mrp: 40, finalPrice: 36, minQty: null},
      },
    });
  });

  it("rejects malformed requests", async () => {
    for (const data of [{}, {productId: ""}, {productId: "a/b"}, {productIds: []}, {productIds: "p1"}]) {
      await expect(
        customer.call("resolveProductPrice", data),
      ).rejects.toEqual(code("invalid-argument"));
    }
  });
});

describe("checkServiceability", () => {
  const check = (location: {lat: number; lng: number}) =>
    customer.call("checkServiceability", location);
  const notServiceable = {serviceable: false, zoneId: null, storeId: null};

  it("serves an address at the store", async () => {
    expect(await check(STORE)).toEqual({
      serviceable: true,
      zoneId: "z1",
      storeId: "store1",
    });
  });

  it("serves an address just inside the 3 km radius", async () => {
    expect(await check(northOfStore(2.99))).toMatchObject({serviceable: true});
  });

  it("does not serve an address just outside the radius", async () => {
    expect(await check(northOfStore(3.01))).toEqual(notServiceable);
  });

  it("does not serve an address far outside every zone", async () => {
    expect(await check({lat: 28.6139, lng: 77.209})).toEqual(notServiceable);
  });

  it("stops serving as soon as the zone is deactivated", async () => {
    await adminDb.doc("zones/z1").update({active: false});
    expect(await check(STORE)).toEqual(notServiceable);
  });

  it("follows a change to the zone's radius", async () => {
    await adminDb.doc("zones/z1").update({radiusKm: 5});
    expect(await check(northOfStore(4))).toMatchObject({serviceable: true});
  });

  it("uses the nearest store where zones overlap", async () => {
    const second = northOfStore(2);
    await adminDb.doc("zones/z2").set({
      name: "North Zone",
      storeId: "store2",
      centerLat: second.lat,
      centerLng: second.lng,
      radiusKm: 5,
      active: true,
    });
    expect(await check(northOfStore(0.5))).toMatchObject({storeId: "store1"});
    expect(await check(northOfStore(1.8))).toMatchObject({storeId: "store2"});
  });

  it("gives a wholesaler the same answer as a customer", async () => {
    expect(
      await approvedWholesaler.call("checkServiceability", STORE),
    ).toMatchObject({serviceable: true, zoneId: "z1"});
  });

  it("refuses a signed-out caller and malformed coordinates", async () => {
    await expect(
      anonymous.call("checkServiceability", STORE),
    ).rejects.toEqual(code("unauthenticated"));
    for (const data of [{}, {lat: 91, lng: 0}, {lat: "26.85", lng: 75.82}]) {
      await expect(
        customer.call("checkServiceability", data),
      ).rejects.toEqual(code("invalid-argument"));
    }
  });
});

describe("approveWholesaler", () => {
  it("lets an admin approve, records who did it, and unlocks wholesale prices", async () => {
    const result = await admin.call("approveWholesaler", {
      uid: USERS.pendingWholesaler,
    });
    expect(result).toEqual({
      uid: USERS.pendingWholesaler,
      wholesaleApprovalStatus: "approved",
    });

    const user = await adminDb.doc(`users/${USERS.pendingWholesaler}`).get();
    expect(user.get("wholesaleApprovalStatus")).toBe("approved");
    expect(user.get("wholesaleReview.by")).toBe(USERS.admin);
    expect(user.get("wholesaleReview.at")).toBeTruthy();

    const price = await pendingWholesaler.call("resolveProductPrice", {
      productId: "p1",
    });
    expect(price).toEqual({mrp: 250, finalPrice: WHOLESALE_PRICE, minQty: 12});
  });

  it("notifies the wholesaler", async () => {
    await admin.call("approveWholesaler", {uid: USERS.pendingWholesaler});
    const push = await waitFor(async () => {
      const outbox = await adminDb
        .collection("_emulatorPushOutbox")
        .where("to", "==", `users/${USERS.pendingWholesaler}`)
        .get();
      return outbox.docs[0]?.data();
    });
    expect(push.data).toEqual({type: "wholesaleApproval", status: "approved"});
  });

  it("lets an admin reject with a reason", async () => {
    await admin.call("approveWholesaler", {
      uid: USERS.pendingWholesaler,
      decision: "rejected",
      reason: "Licence photo is unreadable",
    });
    const user = await adminDb.doc(`users/${USERS.pendingWholesaler}`).get();
    expect(user.get("wholesaleApprovalStatus")).toBe("rejected");
    expect(user.get("wholesaleReview.reason")).toBe("Licence photo is unreadable");
    await expect(
      pendingWholesaler.call("resolveProductPrice", {productId: "p1"}),
    ).rejects.toEqual(code("permission-denied"));
  });

  it("refuses anyone who is not an admin, including the wholesaler themselves", async () => {
    for (const caller of [customer, pendingWholesaler, approvedWholesaler]) {
      await expect(
        caller.call("approveWholesaler", {uid: USERS.pendingWholesaler}),
      ).rejects.toEqual(code("permission-denied"));
    }
    await expect(
      anonymous.call("approveWholesaler", {uid: USERS.pendingWholesaler}),
    ).rejects.toEqual(code("unauthenticated"));
    const user = await adminDb.doc(`users/${USERS.pendingWholesaler}`).get();
    expect(user.get("wholesaleApprovalStatus")).toBe("pending");
  });

  it("refuses to approve a retail customer or an unknown user", async () => {
    await expect(
      admin.call("approveWholesaler", {uid: USERS.customer}),
    ).rejects.toEqual(code("failed-precondition"));
    await expect(
      admin.call("approveWholesaler", {uid: "nobody"}),
    ).rejects.toEqual(code("not-found"));
    await expect(
      admin.call("approveWholesaler", {uid: USERS.pendingWholesaler, decision: "maybe"}),
    ).rejects.toEqual(code("invalid-argument"));
  });
});

describe("processRefund", () => {
  const confirmedOrder = {
    userId: USERS.customer,
    status: "delivered",
    totals: {itemTotal: 391, deliveryFee: 25, handlingFee: 5, grandTotal: 421},
  };

  it("lets an admin refund a cash-on-delivery order in full", async () => {
    await adminDb.doc("orders/o1").set(confirmedOrder);
    const result = await admin.call("processRefund", {
      orderId: "o1",
      reason: "Damaged on arrival",
    });
    expect(result).toEqual({
      orderId: "o1",
      status: "refunded",
      amount: 421,
      gatewayRefundId: null,
    });

    const order = await adminDb.doc("orders/o1").get();
    expect(order.get("status")).toBe("refunded");
    expect(order.get("refund.amount")).toBe(421);
    expect(order.get("refund.by")).toBe(USERS.admin);
    expect(order.get("refund.reason")).toBe("Damaged on arrival");
  });

  it("supports a partial refund and marks the payment record", async () => {
    await adminDb.doc("payments/pay1").set({
      orderId: "o1",
      userId: USERS.customer,
      provider: "cod",
      method: "cod",
      status: "success",
      amount: 421,
    });
    await adminDb.doc("orders/o1").set({...confirmedOrder, paymentId: "pay1"});

    const result = await admin.call<{amount: number}>("processRefund", {
      orderId: "o1",
      reason: "One item missing",
      amount: 100,
    });
    expect(result.amount).toBe(100);
    expect((await adminDb.doc("payments/pay1").get()).get("status")).toBe("refunded");
  });

  it("refuses an online-paid order until the gateway is integrated, changing nothing", async () => {
    await adminDb.doc("payments/pay2").set({
      orderId: "o2",
      userId: USERS.customer,
      provider: "razorpay",
      method: "upi",
      status: "success",
      amount: 421,
    });
    await adminDb.doc("orders/o2").set({...confirmedOrder, paymentId: "pay2"});

    await expect(
      admin.call("processRefund", {orderId: "o2", reason: "Damaged"}),
    ).rejects.toEqual(code("unimplemented"));
    expect((await adminDb.doc("orders/o2").get()).get("status")).toBe("delivered");
    expect((await adminDb.doc("payments/pay2").get()).get("status")).toBe("success");
  });

  it("refuses a second refund, a bad amount, and a missing reason", async () => {
    await adminDb.doc("orders/o1").set(confirmedOrder);
    await expect(
      admin.call("processRefund", {orderId: "o1", reason: "x", amount: 500}),
    ).rejects.toEqual(code("invalid-argument"));
    await expect(
      admin.call("processRefund", {orderId: "o1", reason: "  "}),
    ).rejects.toEqual(code("invalid-argument"));

    await admin.call("processRefund", {orderId: "o1", reason: "Damaged"});
    await expect(
      admin.call("processRefund", {orderId: "o1", reason: "Again"}),
    ).rejects.toEqual(code("failed-precondition"));
  });

  it("refuses an order that was never confirmed, and an unknown order", async () => {
    await adminDb.doc("orders/o3").set({userId: USERS.customer, status: "cancelled"});
    await expect(
      admin.call("processRefund", {orderId: "o3", reason: "x"}),
    ).rejects.toEqual(code("failed-precondition"));
    await expect(
      admin.call("processRefund", {orderId: "missing", reason: "x"}),
    ).rejects.toEqual(code("not-found"));
  });

  it("refuses anyone who is not an admin", async () => {
    await adminDb.doc("orders/o1").set(confirmedOrder);
    await expect(
      customer.call("processRefund", {orderId: "o1", reason: "I want my money"}),
    ).rejects.toEqual(code("permission-denied"));
    await expect(
      anonymous.call("processRefund", {orderId: "o1", reason: "x"}),
    ).rejects.toEqual(code("unauthenticated"));
    expect((await adminDb.doc("orders/o1").get()).get("status")).toBe("delivered");
  });
});
