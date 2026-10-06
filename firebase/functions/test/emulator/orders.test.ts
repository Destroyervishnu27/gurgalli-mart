import {DocumentData, GeoPoint, Timestamp} from "firebase-admin/firestore";
import {beforeEach, describe, expect, it} from "vitest";

import {
  adminDb,
  clearFirestore,
  northOfStore,
  RETAIL_PRICE,
  seedBackend,
  STORE,
  USERS,
  waitFor,
  WHOLESALE_PRICE,
} from "./helpers";

beforeEach(async () => {
  await clearFirestore();
  await seedBackend();
});

const homeAddress = {
  id: "a1",
  label: "Home",
  line1: "12 Shanti Path",
  city: "Jaipur",
  pincode: "302017",
  ...STORE,
};

/** Creates an order the way a buyer app does and waits for the trigger. */
async function placeOrder(order: DocumentData): Promise<DocumentData> {
  const ref = await adminDb.collection("orders").add({
    status: "placed",
    fulfilmentType: "homeDelivery",
    address: homeAddress,
    ...order,
  });
  const processed = await waitFor(async () => {
    const snapshot = await ref.get();
    return snapshot.get("status") !== "placed" && snapshot;
  });
  return {id: ref.id, ...processed.data()};
}

const stockOf = async (productId: string): Promise<number> =>
  (await adminDb.doc(`products/${productId}`).get()).get("stock");

async function pushesTo(path: string): Promise<DocumentData[]> {
  const outbox = await adminDb
    .collection("_emulatorPushOutbox")
    .where("to", "==", path)
    .get();
  return outbox.docs.map((doc) => doc.data());
}

describe("onOrderCreate", () => {
  it("confirms a retail order with server-resolved prices and totals", async () => {
    const order = await placeOrder({
      userId: USERS.customer,
      items: [{productId: "p1", qty: 2}],
    });

    expect(order.status).toBe("confirmed");
    expect(order.accountTypeAtOrder).toBe("customer");
    expect(order.zoneId).toBe("z1");
    expect(order.storeId).toBe("store1");
    expect(order.items).toEqual([
      {
        productId: "p1",
        name: "Whole Wheat Atta",
        image: "https://example.com/atta.png",
        qty: 2,
        mrp: 250,
        unitPrice: RETAIL_PRICE,
      },
    ]);
    expect(order.totals).toEqual({
      itemTotal: 425,
      deliveryFee: 25,
      handlingFee: 5,
      taxes: 0,
      discount: 0,
      grandTotal: 455,
    });
  });

  it("reserves stock", async () => {
    await placeOrder({userId: USERS.customer, items: [{productId: "p1", qty: 2}]});
    expect(await stockOf("p1")).toBe(38);
  });

  it("ignores prices, totals, and account type sent by the client", async () => {
    const order = await placeOrder({
      userId: USERS.customer,
      accountTypeAtOrder: "wholesaler",
      items: [{productId: "p1", qty: 1, unitPrice: 1, mrp: 1}],
      totals: {grandTotal: 1},
    });

    expect(order.status).toBe("confirmed");
    expect(order.accountTypeAtOrder).toBe("customer");
    expect(order.items[0].unitPrice).toBe(RETAIL_PRICE);
    expect(order.totals.grandTotal).toBe(RETAIL_PRICE + 25 + 5);
  });

  it("prices an approved wholesaler's order at the wholesale price", async () => {
    const order = await placeOrder({
      userId: USERS.approvedWholesaler,
      items: [{productId: "p1", qty: 12}],
    });

    expect(order.status).toBe("confirmed");
    expect(order.accountTypeAtOrder).toBe("wholesaler");
    expect(order.items[0].unitPrice).toBe(WHOLESALE_PRICE);
    expect(order.totals.itemTotal).toBe(2160);
    expect(await stockOf("p1")).toBe(28);
  });

  it("cancels a wholesale order below the minimum quantity", async () => {
    const order = await placeOrder({
      userId: USERS.approvedWholesaler,
      items: [{productId: "p1", qty: 5}],
    });

    expect(order.status).toBe("cancelled");
    expect(order.cancelReason).toBe("below-min-qty");
    expect(order.totals).toBeUndefined();
    expect(await stockOf("p1")).toBe(40);
  });

  it("cancels an order from a wholesaler who is not approved", async () => {
    const order = await placeOrder({
      userId: USERS.pendingWholesaler,
      items: [{productId: "p1", qty: 12}],
    });
    expect(order.status).toBe("cancelled");
    expect(order.cancelReason).toBe("wholesaler-not-approved");
    expect(await stockOf("p1")).toBe(40);
  });

  it("cancels an order to an address outside every zone", async () => {
    const order = await placeOrder({
      userId: USERS.customer,
      items: [{productId: "p1", qty: 1}],
      address: {...homeAddress, ...northOfStore(3.01)},
    });
    expect(order.status).toBe("cancelled");
    expect(order.cancelReason).toBe("not-serviceable");
    expect(await stockOf("p1")).toBe(40);
  });

  it("accepts an order to an address just inside the zone", async () => {
    const order = await placeOrder({
      userId: USERS.customer,
      items: [{productId: "p1", qty: 1}],
      address: {...homeAddress, ...northOfStore(2.99)},
    });
    expect(order.status).toBe("confirmed");
  });

  it("cancels an order once its only zone is deactivated", async () => {
    await adminDb.doc("zones/z1").update({active: false});
    const order = await placeOrder({
      userId: USERS.customer,
      items: [{productId: "p1", qty: 1}],
    });
    expect(order.cancelReason).toBe("not-serviceable");
  });

  it("cancels an order for more than is in stock, leaving stock untouched", async () => {
    const order = await placeOrder({
      userId: USERS.customer,
      items: [{productId: "p1", qty: 41}],
    });
    expect(order.status).toBe("cancelled");
    expect(order.cancelReason).toBe("out-of-stock");
    expect(await stockOf("p1")).toBe(40);
  });

  it("cancels an order with an unknown product or invalid items", async () => {
    const unknown = await placeOrder({
      userId: USERS.customer,
      items: [{productId: "missing", qty: 1}],
    });
    expect(unknown.cancelReason).toBe("product-unavailable");

    const invalid = await placeOrder({
      userId: USERS.customer,
      items: [{productId: "p1", qty: -3}],
    });
    expect(invalid.cancelReason).toBe("invalid-items");

    const empty = await placeOrder({userId: USERS.customer, items: []});
    expect(empty.cancelReason).toBe("empty-order");
    expect(await stockOf("p1")).toBe(40);
  });

  it("confirms a pickup order with no delivery fee", async () => {
    const order = await placeOrder({
      userId: USERS.customer,
      fulfilmentType: "pickupPoint",
      address: null,
      pickupZoneId: "z1",
      items: [{productId: "p1", qty: 1}],
    });

    expect(order.status).toBe("confirmed");
    expect(order.totals.deliveryFee).toBe(0);
    expect(order.totals.grandTotal).toBe(RETAIL_PRICE + 5);
    expect(order.storeId).toBe("store1");
    expect(order.deliveryPartnerId).toBeUndefined();
  });

  it("never assigns a delivery partner to a pickup order", async () => {
    await adminDb.doc("deliveryPartners/near").set({
      name: "Ravi",
      phone: "+919000000010",
      kycStatus: "approved",
      isOnline: true,
      currentLocation: new GeoPoint(STORE.lat, STORE.lng),
    });
    const order = await placeOrder({
      userId: USERS.customer,
      fulfilmentType: "pickupPoint",
      address: null,
      pickupZoneId: "z1",
      items: [{productId: "p1", qty: 1}],
    });
    await new Promise((resolve) => setTimeout(resolve, 2500));

    const after = await adminDb.doc(`orders/${order.id}`).get();
    expect(after.get("status")).toBe("confirmed");
    expect(after.get("deliveryPartnerId")).toBeUndefined();
    expect((await adminDb.collection("deliveries").get()).size).toBe(0);
  });

  it("cancels a pickup order with an unknown or inactive pickup point", async () => {
    const unknown = await placeOrder({
      userId: USERS.customer,
      fulfilmentType: "pickupPoint",
      address: null,
      pickupZoneId: "nowhere",
      items: [{productId: "p1", qty: 1}],
    });
    expect(unknown.cancelReason).toBe("pickup-unavailable");

    await adminDb.doc("zones/z1").update({active: false});
    const inactive = await placeOrder({
      userId: USERS.customer,
      fulfilmentType: "pickupPoint",
      address: null,
      pickupZoneId: "z1",
      items: [{productId: "p1", qty: 1}],
    });
    expect(inactive.cancelReason).toBe("pickup-unavailable");
    expect(await stockOf("p1")).toBe(40);
  });

  it("records a pending cash-on-delivery payment for the server total", async () => {
    const order = await placeOrder({
      userId: USERS.customer,
      items: [{productId: "p1", qty: 2}],
    });

    expect(order.paymentMethod).toBe("cod");
    const payment = await adminDb.doc(`payments/${order.paymentId}`).get();
    expect(payment.data()).toMatchObject({
      orderId: order.id,
      userId: USERS.customer,
      provider: "cod",
      method: "cod",
      status: "pending",
      amount: 455,
    });
  });

  it("cancels an order that asks for any other payment method", async () => {
    const order = await placeOrder({
      userId: USERS.customer,
      paymentMethod: "upi",
      items: [{productId: "p1", qty: 1}],
    });
    expect(order.status).toBe("cancelled");
    expect(order.cancelReason).toBe("payment-method-unavailable");
    expect((await adminDb.collection("payments").get()).size).toBe(0);
  });

  it("empties the cart once the order is confirmed", async () => {
    const cart = adminDb.doc(`carts/${USERS.customer}`);
    await cart.set({items: [{productId: "p1", qty: 2}], updatedAt: null});

    await placeOrder({userId: USERS.customer, items: [{productId: "p1", qty: 2}]});

    expect((await cart.get()).get("items")).toEqual([]);
  });

  it("leaves the cart alone when the order is cancelled", async () => {
    const cart = adminDb.doc(`carts/${USERS.customer}`);
    await cart.set({items: [{productId: "p1", qty: 41}], updatedAt: null});

    const order = await placeOrder({
      userId: USERS.customer,
      items: [{productId: "p1", qty: 41}],
    });

    expect(order.status).toBe("cancelled");
    expect((await cart.get()).get("items")).toEqual([{productId: "p1", qty: 41}]);
  });

  it("accepts a slot later today and keeps it on the order", async () => {
    const start = Timestamp.fromMillis(Date.now() + 60 * 60 * 1000);
    const end = Timestamp.fromMillis(Date.now() + 3 * 60 * 60 * 1000);
    const order = await placeOrder({
      userId: USERS.customer,
      slot: {start, end},
      items: [{productId: "p1", qty: 1}],
    });

    expect(order.status).toBe("confirmed");
    expect(order.slot.start.toMillis()).toBe(start.toMillis());
    expect(order.slot.end.toMillis()).toBe(end.toMillis());
  });

  it("cancels an order whose slot has passed, is backwards, or is too far ahead", async () => {
    const at = (hours: number) => Timestamp.fromMillis(Date.now() + hours * 60 * 60 * 1000);
    const slots = [
      {start: at(-4), end: at(-2)},
      {start: at(3), end: at(1)},
      {start: at(24 * 5), end: at(24 * 5 + 2)},
      {start: "4pm", end: "6pm"},
    ];
    for (const slot of slots) {
      const order = await placeOrder({
        userId: USERS.customer,
        slot,
        items: [{productId: "p1", qty: 1}],
      });
      expect(order.cancelReason).toBe("invalid-slot");
    }
    expect(await stockOf("p1")).toBe(40);
  });

  it("stores the handover code where the order document does not expose it", async () => {
    const order = await placeOrder({
      userId: USERS.customer,
      items: [{productId: "p1", qty: 1}],
    });
    const secret = await adminDb.doc(`orders/${order.id}/private/delivery`).get();

    expect(secret.get("otp")).toMatch(/^\d{4}$/);
    expect(JSON.stringify(order)).not.toContain(secret.get("otp"));
  });

  it("offers the delivery to the nearest approved, online partner", async () => {
    const partner = (location: {lat: number; lng: number}, extra = {}) => ({
      name: "Partner",
      phone: "+919000000010",
      kycStatus: "approved",
      isOnline: true,
      currentLocation: new GeoPoint(location.lat, location.lng),
      fcmTokens: ["token-partner"],
      ...extra,
    });
    await adminDb.doc("deliveryPartners/near").set(partner(northOfStore(0.4), {name: "Ravi"}));
    await adminDb.doc("deliveryPartners/far").set(partner(northOfStore(2.5)));
    await adminDb.doc("deliveryPartners/offline").set(partner(STORE, {isOnline: false}));
    await adminDb.doc("deliveryPartners/unverified").set(partner(STORE, {kycStatus: "pending"}));

    const placed = await placeOrder({
      userId: USERS.customer,
      items: [{productId: "p1", qty: 1}],
    });
    const order = await waitFor(async () => {
      const snapshot = await adminDb.doc(`orders/${placed.id}`).get();
      return snapshot.get("deliveryPartnerId") && snapshot;
    });
    expect(order.get("deliveryPartnerId")).toBe("near");

    const delivery = await adminDb.doc(`deliveries/${order.get("deliveryId")}`).get();
    expect(delivery.data()).toMatchObject({
      orderId: placed.id,
      partnerId: "near",
      userId: USERS.customer,
      partnerName: "Ravi",
      status: "assigned",
    });
    expect(delivery.get("otp")).toBeUndefined();

    const pushes = await waitFor(async () => {
      const found = await pushesTo("deliveryPartners/near");
      return found.length > 0 && found;
    });
    expect(pushes[0].data).toMatchObject({type: "deliveryRequest", orderId: placed.id});
  });

  it("leaves the order unassigned when no partner is online", async () => {
    const order = await placeOrder({
      userId: USERS.customer,
      items: [{productId: "p1", qty: 1}],
    });
    expect(order.status).toBe("confirmed");
    expect(order.deliveryPartnerId).toBeUndefined();
  });
});

describe("onOrderStatusUpdate", () => {
  const statusPushes = async (count: number): Promise<string[]> => {
    const pushes = await waitFor(async () => {
      const found = await pushesTo(`users/${USERS.customer}`);
      return found.length >= count && found;
    });
    return pushes.map((push) => push.data.status).sort();
  };

  it("notifies the buyer when the order is confirmed", async () => {
    const order = await placeOrder({
      userId: USERS.customer,
      items: [{productId: "p1", qty: 1}],
    });
    const pushes = await waitFor(async () => {
      const found = await pushesTo(`users/${USERS.customer}`);
      return found.length > 0 && found;
    });
    expect(pushes[0]).toMatchObject({
      title: "Order confirmed",
      data: {type: "orderStatus", orderId: order.id, status: "confirmed"},
    });
  });

  it("notifies the buyer at each later status change", async () => {
    const order = await placeOrder({
      userId: USERS.customer,
      items: [{productId: "p1", qty: 1}],
    });
    const ref = adminDb.doc(`orders/${order.id}`);
    await ref.update({status: "packed"});
    await ref.update({status: "outForDelivery"});
    await ref.update({status: "delivered"});

    expect(await statusPushes(4)).toEqual(
      ["confirmed", "delivered", "outForDelivery", "packed"],
    );
  });

  it("tells the buyer why a rejected order was cancelled", async () => {
    await placeOrder({
      userId: USERS.customer,
      items: [{productId: "p1", qty: 41}],
    });
    const pushes = await waitFor(async () => {
      const found = await pushesTo(`users/${USERS.customer}`);
      return found.length > 0 && found;
    });
    expect(pushes[0].title).toBe("Order cancelled");
    expect(pushes[0].body).toBe("Whole Wheat Atta is out of stock.");
  });

  it("stays silent when an update does not change the status", async () => {
    const order = await placeOrder({
      userId: USERS.customer,
      items: [{productId: "p1", qty: 1}],
    });
    expect(await statusPushes(1)).toEqual(["confirmed"]);

    await adminDb.doc(`orders/${order.id}`).update({note: "Leave at the gate"});
    await new Promise((resolve) => setTimeout(resolve, 3000));
    expect(await pushesTo(`users/${USERS.customer}`)).toHaveLength(1);
  });
});
