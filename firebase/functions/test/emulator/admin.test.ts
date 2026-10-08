import {DocumentData, GeoPoint} from "firebase-admin/firestore";
import {afterAll, beforeAll, beforeEach, describe, expect, it} from "vitest";

import {
  adminDb,
  Caller,
  callerFor,
  clearFirestore,
  northOfStore,
  seedBackend,
  STORE,
  USERS,
  waitFor,
} from "./helpers";

let admin: Caller;
let customer: Caller;
let ravi: Caller;

beforeAll(async () => {
  admin = await callerFor(USERS.admin, {admin: true});
  customer = await callerFor(USERS.customer);
  ravi = await callerFor("ravi");
});

afterAll(async () => {
  await Promise.all([admin, customer, ravi].map((caller) => caller.close()));
});

beforeEach(async () => {
  await clearFirestore();
  await seedBackend();
});

const addPartner = (id: string, extra: DocumentData = {}) =>
  adminDb.doc(`deliveryPartners/${id}`).set({
    name: id === "ravi" ? "Ravi" : "Meena",
    phone: "+919000000010",
    kycStatus: "approved",
    isOnline: true,
    currentLocation: new GeoPoint(STORE.lat, STORE.lng),
    fcmTokens: [`token-${id}`],
    ...extra,
  });

const order = (id: string) => adminDb.doc(`orders/${id}`);
const delivery = (id: string) => adminDb.doc(`deliveries/${id}`);
const partner = (id: string) => adminDb.doc(`deliveryPartners/${id}`);
const stock = async (): Promise<number> =>
  (await adminDb.doc("products/p1").get()).get("stock");

/** Places an order and waits until it is confirmed. */
async function placeOrder(extra: DocumentData = {}): Promise<string> {
  const ref = await adminDb.collection("orders").add({
    userId: USERS.customer,
    items: [{productId: "p1", qty: 3}],
    status: "placed",
    fulfilmentType: "homeDelivery",
    address: {id: "a1", label: "Home", line1: "12 Shanti Path", city: "Jaipur", pincode: "302017", ...northOfStore(1)},
    createdAt: new Date(),
    ...extra,
  });
  await waitFor(async () => (await ref.get()).get("status") === "confirmed");
  return ref.id;
}

/** Waits until the order is held by [partnerId], and returns the delivery id. */
const heldBy = (orderId: string, partnerId: string): Promise<string> =>
  waitFor(async () => {
    const snapshot = await order(orderId).get();
    return snapshot.get("deliveryPartnerId") === partnerId && snapshot.get("deliveryId");
  });

async function pushTypes(path: string): Promise<string[]> {
  const outbox = await adminDb.collection("_emulatorPushOutbox").where("to", "==", path).get();
  return outbox.docs.map((doc) => doc.get("data")?.type);
}

/** The code and message a refused call failed with. */
const refusal = (call: Promise<unknown>): Promise<unknown> =>
  call.then(
    () => "succeeded",
    (error: {code: string; message: string}) => ({
      code: error.code,
      message: error.message.replace(/ \[\d+\]$/, ""),
    }),
  );

describe("assignDelivery", () => {
  it("gives a waiting order to a partner who is off duty", async () => {
    await addPartner("ravi", {isOnline: false});
    const orderId = await placeOrder();

    const result = await admin.call<{deliveryId: string}>("assignDelivery", {
      orderId,
      partnerId: "ravi",
    });

    const assigned = await delivery(result.deliveryId).get();
    expect(assigned.data()).toMatchObject({
      orderId,
      partnerId: "ravi",
      status: "assigned",
      earning: 30,
    });
    expect((await order(orderId).get()).data()).toMatchObject({
      deliveryPartnerId: "ravi",
      deliveryId: result.deliveryId,
      awaitingPartner: false,
    });
    expect((await partner("ravi").get()).get("activeDeliveryId")).toBe(result.deliveryId);
    expect(await pushTypes("deliveryPartners/ravi")).toContain("deliveryRequest");
  });

  it("moves an order from one partner to another, even one who declined it", async () => {
    await addPartner("ravi");
    const orderId = await placeOrder();
    const first = await heldBy(orderId, "ravi");
    await addPartner("meena", {isOnline: false});
    await order(orderId).update({declinedBy: ["meena"]});

    const result = await admin.call<{deliveryId: string}>("assignDelivery", {
      orderId,
      partnerId: "meena",
    });

    expect((await delivery(first).get()).get("status")).toBe("cancelled");
    expect((await partner("ravi").get()).get("activeDeliveryId")).toBeUndefined();
    expect((await delivery(result.deliveryId).get()).get("partnerId")).toBe("meena");
    expect((await order(orderId).get()).get("deliveryPartnerId")).toBe("meena");
    expect(await pushTypes("deliveryPartners/ravi")).toContain("deliveryCancelled");
  });

  it("refuses a partner who is busy, unapproved, or already has the order", async () => {
    await addPartner("ravi");
    const held = await placeOrder();
    await heldBy(held, "ravi");
    await addPartner("meena", {kycStatus: "pending"});
    const waiting = await placeOrder();

    expect(await refusal(admin.call("assignDelivery", {orderId: waiting, partnerId: "ravi"}))).toEqual({
      code: "functions/failed-precondition",
      message: "That partner is busy with another order.",
    });
    expect(await refusal(admin.call("assignDelivery", {orderId: waiting, partnerId: "meena"}))).toEqual({
      code: "functions/failed-precondition",
      message: "That partner is not approved.",
    });
    expect(await refusal(admin.call("assignDelivery", {orderId: held, partnerId: "ravi"}))).toEqual({
      code: "functions/failed-precondition",
      message: "That partner already has this order.",
    });
    expect((await order(waiting).get()).get("deliveryPartnerId")).toBeUndefined();
  });

  it("will not reassign an order that has left the store, or a pickup order", async () => {
    await addPartner("ravi");
    await addPartner("meena", {isOnline: false});
    const orderId = await placeOrder();
    const deliveryId = await heldBy(orderId, "ravi");
    await ravi.call("updateDeliveryStatus", {deliveryId, action: "accept"});
    await ravi.call("updateDeliveryStatus", {deliveryId, action: "pickedUp"});
    const pickup = await placeOrder({fulfilmentType: "pickupPoint", pickupZoneId: "z1", address: null});

    await expect(
      admin.call("assignDelivery", {orderId, partnerId: "meena"}),
    ).rejects.toMatchObject({code: "functions/failed-precondition"});
    await expect(
      admin.call("assignDelivery", {orderId: pickup, partnerId: "meena"}),
    ).rejects.toMatchObject({code: "functions/failed-precondition"});
    expect((await order(orderId).get()).get("deliveryPartnerId")).toBe("ravi");
  });

  it("is for admins only", async () => {
    await addPartner("ravi");
    const orderId = await placeOrder();

    await expect(
      customer.call("assignDelivery", {orderId, partnerId: "ravi"}),
    ).rejects.toMatchObject({code: "functions/permission-denied"});
    await expect(
      ravi.call("assignDelivery", {orderId, partnerId: "ravi"}),
    ).rejects.toMatchObject({code: "functions/permission-denied"});
    await expect(admin.call("assignDelivery", {orderId})).rejects.toMatchObject({
      code: "functions/invalid-argument",
    });
  });
});

describe("cancelOrder", () => {
  it("puts the stock back and closes the payment", async () => {
    const orderId = await placeOrder();
    expect(await stock()).toBe(37);

    const result = await admin.call("cancelOrder", {orderId, reason: "Item damaged in store"});

    expect(result).toEqual({orderId, status: "cancelled"});
    expect(await stock()).toBe(40);
    const cancelled = await order(orderId).get();
    expect(cancelled.data()).toMatchObject({
      status: "cancelled",
      cancelReason: "cancelled-by-admin",
      cancelMessage: "Item damaged in store",
      cancelledBy: USERS.admin,
      awaitingPartner: false,
    });
    const payment = await adminDb.doc(`payments/${cancelled.get("paymentId")}`).get();
    expect(payment.get("status")).toBe("failed");
  });

  it("tells the buyer why", async () => {
    const orderId = await placeOrder();

    await admin.call("cancelOrder", {orderId, reason: "Item damaged in store"});

    const pushes = await waitFor(async () => {
      const outbox = await adminDb
        .collection("_emulatorPushOutbox")
        .where("to", "==", `users/${USERS.customer}`)
        .get();
      const found = outbox.docs.map((doc) => doc.data()).filter((push) => push.data?.status === "cancelled");
      return found.length > 0 && found;
    });
    expect(pushes[0].body).toBe("Item damaged in store");
  });

  it("frees the partner holding the order and gives them the next one", async () => {
    await addPartner("ravi");
    const first = await placeOrder();
    const deliveryId = await heldBy(first, "ravi");
    await ravi.call("updateDeliveryStatus", {deliveryId, action: "accept"});
    const second = await placeOrder();

    await admin.call("cancelOrder", {orderId: first, reason: "Customer asked"});

    expect((await delivery(deliveryId).get()).get("status")).toBe("cancelled");
    expect(await pushTypes("deliveryPartners/ravi")).toContain("deliveryCancelled");
    await heldBy(second, "ravi");
  });

  it("refuses an order that is delivered or already cancelled", async () => {
    const orderId = await placeOrder();
    await admin.call("cancelOrder", {orderId, reason: "Customer asked"});

    expect(await refusal(admin.call("cancelOrder", {orderId, reason: "Again"}))).toEqual({
      code: "functions/failed-precondition",
      message: "This order is already closed.",
    });
    expect(await stock()).toBe(40);

    const delivered = await placeOrder();
    await order(delivered).update({status: "delivered"});
    expect(await refusal(admin.call("cancelOrder", {orderId: delivered, reason: "Late"}))).toEqual({
      code: "functions/failed-precondition",
      message: "A delivered order cannot be cancelled. Refund it instead.",
    });
    expect(await stock()).toBe(37);
  });

  it("needs a reason, and an admin", async () => {
    const orderId = await placeOrder();

    await expect(admin.call("cancelOrder", {orderId, reason: "  "})).rejects.toMatchObject({
      code: "functions/invalid-argument",
    });
    await expect(
      customer.call("cancelOrder", {orderId, reason: "Changed my mind"}),
    ).rejects.toMatchObject({code: "functions/permission-denied"});
    expect((await order(orderId).get()).get("status")).toBe("confirmed");
  });
});

describe("approveDeliveryPartner", () => {
  it("approves a partner and tells them", async () => {
    await addPartner("ravi", {kycStatus: "pending", isOnline: false, rejectionReason: "Old reason"});

    const result = await admin.call("approveDeliveryPartner", {partnerId: "ravi"});

    expect(result).toEqual({partnerId: "ravi", kycStatus: "approved"});
    const approved = await partner("ravi").get();
    expect(approved.get("kycStatus")).toBe("approved");
    expect(approved.get("rejectionReason")).toBeUndefined();
    expect(approved.get("kycReview").by).toBe(USERS.admin);
    expect(await pushTypes("deliveryPartners/ravi")).toContain("kycReview");
  });

  it("rejects with a reason the partner can read, and takes them off duty", async () => {
    await addPartner("ravi");

    await admin.call("approveDeliveryPartner", {
      partnerId: "ravi",
      decision: "rejected",
      reason: "The licence photo is blurred.",
    });

    expect((await partner("ravi").get()).data()).toMatchObject({
      kycStatus: "rejected",
      rejectionReason: "The licence photo is blurred.",
      isOnline: false,
    });
  });

  it("will not reject without a reason, or while the partner holds an order", async () => {
    await addPartner("ravi");
    const orderId = await placeOrder();
    await heldBy(orderId, "ravi");

    await expect(
      admin.call("approveDeliveryPartner", {partnerId: "ravi", decision: "rejected"}),
    ).rejects.toMatchObject({code: "functions/invalid-argument"});
    await expect(
      admin.call("approveDeliveryPartner", {partnerId: "ravi", decision: "rejected", reason: "Fake ID"}),
    ).rejects.toMatchObject({code: "functions/failed-precondition"});
    expect((await partner("ravi").get()).get("kycStatus")).toBe("approved");
  });

  it("is for admins only, and for partners that exist", async () => {
    await addPartner("ravi", {kycStatus: "pending"});

    await expect(
      ravi.call("approveDeliveryPartner", {partnerId: "ravi"}),
    ).rejects.toMatchObject({code: "functions/permission-denied"});
    await expect(
      admin.call("approveDeliveryPartner", {partnerId: "nobody"}),
    ).rejects.toMatchObject({code: "functions/not-found"});
    await expect(
      admin.call("approveDeliveryPartner", {partnerId: "ravi", decision: "maybe"}),
    ).rejects.toMatchObject({code: "functions/invalid-argument"});
    expect((await partner("ravi").get()).get("kycStatus")).toBe("pending");
  });
});

describe("completePickup", () => {
  const pickup = () =>
    placeOrder({fulfilmentType: "pickupPoint", pickupZoneId: "z1", address: null});
  const code = async (orderId: string): Promise<string> =>
    (await order(orderId).collection("private").doc("delivery").get()).get("otp");
  const wrong = (otp: string): string => (otp === "0000" ? "1111" : "0000");

  it("hands the order over for the buyer's code and takes the cash", async () => {
    const orderId = await pickup();

    const result = await admin.call("completePickup", {orderId, otp: await code(orderId)});

    expect(result).toEqual({orderId, status: "delivered"});
    const collected = await order(orderId).get();
    expect(collected.get("status")).toBe("delivered");
    expect(collected.get("deliveredAt")).toBeTruthy();
    const payment = await adminDb.doc(`payments/${collected.get("paymentId")}`).get();
    expect(payment.data()).toMatchObject({status: "success", collectedBy: USERS.admin});
  });

  it("refuses a wrong code and says how many tries are left", async () => {
    const orderId = await pickup();

    expect(
      await refusal(admin.call("completePickup", {orderId, otp: wrong(await code(orderId))})),
    ).toEqual({
      code: "functions/invalid-argument",
      message: "That code is not correct. 4 tries left.",
    });
    expect((await order(orderId).get()).get("status")).toBe("confirmed");
  });

  it("is not for delivery orders, closed orders, or anyone but an admin", async () => {
    const delivery = await placeOrder();
    const orderId = await pickup();
    const otp = await code(orderId);

    await expect(
      admin.call("completePickup", {orderId: delivery, otp: await code(delivery)}),
    ).rejects.toMatchObject({code: "functions/failed-precondition"});
    await expect(
      customer.call("completePickup", {orderId, otp}),
    ).rejects.toMatchObject({code: "functions/permission-denied"});
    await expect(admin.call("completePickup", {orderId, otp: "12"})).rejects.toMatchObject({
      code: "functions/invalid-argument",
    });

    await admin.call("completePickup", {orderId, otp});
    await expect(admin.call("completePickup", {orderId, otp})).rejects.toMatchObject({
      code: "functions/failed-precondition",
    });
  });
});
