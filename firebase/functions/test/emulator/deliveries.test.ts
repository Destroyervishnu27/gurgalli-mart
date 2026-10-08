import {DocumentData, DocumentSnapshot, GeoPoint} from "firebase-admin/firestore";
import {afterAll, beforeAll, beforeEach, describe, expect, it} from "vitest";

import {
  adminDb,
  Caller,
  callerFor,
  clearFirestore,
  northOfStore,
  RETAIL_PRICE,
  seedBackend,
  STORE,
  USERS,
  waitFor,
} from "./helpers";

let ravi: Caller;
let meena: Caller;
let customer: Caller;

beforeAll(async () => {
  ravi = await callerFor("ravi");
  meena = await callerFor("meena");
  customer = await callerFor(USERS.customer);
});

afterAll(async () => {
  await Promise.all([ravi, meena, customer].map((caller) => caller.close()));
});

beforeEach(async () => {
  await clearFirestore();
  await seedBackend();
});

/** An approved partner on duty, `km` north of the store. */
const addPartner = (id: string, km: number, extra: DocumentData = {}) =>
  adminDb.doc(`deliveryPartners/${id}`).set({
    name: id === "ravi" ? "Ravi" : "Meena",
    phone: id === "ravi" ? "+919000000010" : "+919000000011",
    kycStatus: "approved",
    isOnline: true,
    currentLocation: new GeoPoint(northOfStore(km).lat, STORE.lng),
    fcmTokens: [`token-${id}`],
    ...extra,
  });

/** Two kilometres from the store, so the partner is paid 25 + 2 x 5. */
const address = {
  id: "a1",
  label: "Home",
  line1: "12 Shanti Path",
  city: "Jaipur",
  pincode: "302017",
  ...northOfStore(2),
};

const order = (id: string) => adminDb.doc(`orders/${id}`);
const delivery = (id: string) => adminDb.doc(`deliveries/${id}`);
const partner = (id: string) => adminDb.doc(`deliveryPartners/${id}`);

/** Places a home-delivery order and waits until it is confirmed. */
async function placeOrder(qty = 2): Promise<string> {
  const ref = await adminDb.collection("orders").add({
    userId: USERS.customer,
    items: [{productId: "p1", qty}],
    status: "placed",
    fulfilmentType: "homeDelivery",
    address,
    createdAt: new Date(),
  });
  await waitFor(async () => (await ref.get()).get("status") === "confirmed");
  return ref.id;
}

/** Waits until the order is on offer to someone, and returns the delivery. */
async function offeredDelivery(
  orderId: string,
  to?: string,
): Promise<DocumentSnapshot> {
  const id = await waitFor(async () => {
    const snapshot = await order(orderId).get();
    const partnerId = snapshot.get("deliveryPartnerId");
    return partnerId && (!to || partnerId === to) && snapshot.get("deliveryId");
  });
  return delivery(id).get();
}

const handoverCode = async (orderId: string): Promise<string> =>
  (await order(orderId).collection("private").doc("delivery").get()).get("otp");

/** The code and message a refused call failed with. */
const refusal = (call: Promise<unknown>): Promise<unknown> =>
  call.then(
    () => "succeeded",
    (error: {code: string; message: string}) => ({
      code: error.code,
      // The emulator appends the HTTP status, e.g. " [400]".
      message: error.message.replace(/ \[\d+\]$/, ""),
    }),
  );

const wrongCodeFor = (code: string): string => (code === "0000" ? "1111" : "0000");

async function pushesTo(path: string): Promise<DocumentData[]> {
  const outbox = await adminDb
    .collection("_emulatorPushOutbox")
    .where("to", "==", path)
    .get();
  return outbox.docs.map((doc) => doc.data());
}

describe("offering an order", () => {
  it("tells the partner what the job is and what it pays", async () => {
    await adminDb.doc("zones/z1").update({storeAddress: "Shop 4, Main Road"});
    await addPartner("ravi", 0.4);
    const orderId = await placeOrder(2);
    const offer = await offeredDelivery(orderId);

    expect(offer.data()).toMatchObject({
      orderId,
      partnerId: "ravi",
      userId: USERS.customer,
      partnerName: "Ravi",
      status: "assigned",
      distanceKm: 2,
      earning: 35,
      cashToCollect: RETAIL_PRICE * 2 + 25 + 5,
      itemCount: 2,
      storeName: "Malviya Nagar Zone",
      storeAddress: "Shop 4, Main Road",
      storeLat: STORE.lat,
      dropAddress: "12 Shanti Path, Jaipur, 302017",
      customerName: "Asha",
      customerPhone: "+919000000001",
    });
    expect((await order(orderId).get()).get("awaitingPartner")).toBe(false);
    expect((await partner("ravi").get()).get("activeDeliveryId")).toBe(offer.id);
  });

  it("names a shop by its business name when the buyer gave no other", async () => {
    await adminDb
      .doc(`users/${USERS.customer}`)
      .update({name: "", businessName: "Asha Stores"});
    await addPartner("ravi", 0.4);

    const offer = await offeredDelivery(await placeOrder());

    expect(offer.get("customerName")).toBe("Asha Stores");
  });

  it("uses the admin's pay rates", async () => {
    await adminDb.doc("settings/delivery").set({basePay: 40, perKmPay: 10});
    await addPartner("ravi", 0.4);
    const offer = await offeredDelivery(await placeOrder());

    expect(offer.get("earning")).toBe(60);
  });

  it("gives a partner one order at a time, and the next when they finish", async () => {
    await addPartner("ravi", 0.4);
    const first = await placeOrder();
    const firstOffer = await offeredDelivery(first);
    const second = await placeOrder();

    expect((await order(second).get()).data()).toMatchObject({
      status: "confirmed",
      awaitingPartner: true,
    });
    expect((await order(second).get()).get("deliveryPartnerId")).toBeUndefined();

    await ravi.call("updateDeliveryStatus", {deliveryId: firstOffer.id, action: "accept"});
    await ravi.call("updateDeliveryStatus", {deliveryId: firstOffer.id, action: "pickedUp"});
    await ravi.call("updateDeliveryStatus", {
      deliveryId: firstOffer.id,
      action: "deliver",
      otp: await handoverCode(first),
    });

    const next = await offeredDelivery(second, "ravi");
    expect(next.get("status")).toBe("assigned");
  });
});

describe("updateDeliveryStatus", () => {
  it("accepts an offer and tells the buyer who is coming", async () => {
    await addPartner("ravi", 0.4);
    const orderId = await placeOrder();
    const offer = await offeredDelivery(orderId);

    const result = await ravi.call("updateDeliveryStatus", {
      deliveryId: offer.id,
      action: "accept",
    });

    expect(result).toEqual({deliveryId: offer.id, status: "accepted"});
    expect((await delivery(offer.id).get()).get("status")).toBe("accepted");
    const pushes = await pushesTo(`users/${USERS.customer}`);
    expect(pushes.map((push) => push.data?.type)).toContain("deliveryAccepted");
    expect(pushes.find((push) => push.data?.type === "deliveryAccepted")?.body).toContain("Ravi");
  });

  it("passes a rejected order to the next nearest partner", async () => {
    await addPartner("ravi", 0.4);
    await addPartner("meena", 1.5);
    const orderId = await placeOrder();
    const offer = await offeredDelivery(orderId, "ravi");

    await ravi.call("updateDeliveryStatus", {deliveryId: offer.id, action: "reject"});

    const next = await offeredDelivery(orderId, "meena");
    expect(next.get("status")).toBe("assigned");
    expect((await delivery(offer.id).get()).get("status")).toBe("rejected");
    expect((await partner("ravi").get()).get("activeDeliveryId")).toBeUndefined();
    expect((await order(orderId).get()).get("declinedBy")).toEqual(["ravi"]);
  });

  it("leaves a rejected order waiting when nobody else is free", async () => {
    await addPartner("ravi", 0.4);
    const orderId = await placeOrder();
    const offer = await offeredDelivery(orderId);

    await ravi.call("updateDeliveryStatus", {deliveryId: offer.id, action: "reject"});

    const after = await order(orderId).get();
    expect(after.get("awaitingPartner")).toBe(true);
    expect(after.get("deliveryPartnerId")).toBeUndefined();
    expect(after.get("deliveryId")).toBeUndefined();
  });

  it("marks the order out for delivery when it is picked up", async () => {
    await addPartner("ravi", 0.4);
    const orderId = await placeOrder();
    const offer = await offeredDelivery(orderId);

    await ravi.call("updateDeliveryStatus", {deliveryId: offer.id, action: "accept"});
    await ravi.call("updateDeliveryStatus", {deliveryId: offer.id, action: "pickedUp"});

    expect((await order(orderId).get()).get("status")).toBe("outForDelivery");
    expect((await delivery(offer.id).get()).get("status")).toBe("pickedUp");
  });

  it("delivers with the buyer's code: cash collected, earning credited", async () => {
    await addPartner("ravi", 0.4, {balance: 100, cashInHand: 50, deliveredCount: 3});
    const orderId = await placeOrder(2);
    const offer = await offeredDelivery(orderId);
    await ravi.call("updateDeliveryStatus", {deliveryId: offer.id, action: "accept"});
    await ravi.call("updateDeliveryStatus", {deliveryId: offer.id, action: "pickedUp"});

    const result = await ravi.call("updateDeliveryStatus", {
      deliveryId: offer.id,
      action: "deliver",
      otp: await handoverCode(orderId),
    });

    expect(result).toEqual({deliveryId: offer.id, status: "delivered"});
    const delivered = await order(orderId).get();
    expect(delivered.get("status")).toBe("delivered");
    expect(delivered.get("deliveredAt")).toBeTruthy();
    expect((await delivery(offer.id).get()).get("deliveredAt")).toBeTruthy();
    const payment = await adminDb.doc(`payments/${delivered.get("paymentId")}`).get();
    expect(payment.data()).toMatchObject({status: "success", collectedBy: "ravi"});
    const total = RETAIL_PRICE * 2 + 25 + 5;
    expect((await partner("ravi").get()).data()).toMatchObject({
      balance: 135,
      cashInHand: 50 + total,
      deliveredCount: 4,
    });
    expect((await partner("ravi").get()).get("activeDeliveryId")).toBeUndefined();
  });

  it("refuses a wrong code and says how many tries are left", async () => {
    await addPartner("ravi", 0.4);
    const orderId = await placeOrder();
    const offer = await offeredDelivery(orderId);
    await ravi.call("updateDeliveryStatus", {deliveryId: offer.id, action: "accept"});
    await ravi.call("updateDeliveryStatus", {deliveryId: offer.id, action: "pickedUp"});
    const wrong = wrongCodeFor(await handoverCode(orderId));

    expect(
      await refusal(
        ravi.call("updateDeliveryStatus", {deliveryId: offer.id, action: "deliver", otp: wrong}),
      ),
    ).toEqual({
      code: "functions/invalid-argument",
      message: "That code is not correct. 4 tries left.",
    });
    expect((await order(orderId).get()).get("status")).toBe("outForDelivery");
    expect((await partner("ravi").get()).get("balance")).toBeUndefined();
  });

  it("locks the delivery after five wrong codes, even for the right one", async () => {
    await addPartner("ravi", 0.4);
    const orderId = await placeOrder();
    const offer = await offeredDelivery(orderId);
    await ravi.call("updateDeliveryStatus", {deliveryId: offer.id, action: "accept"});
    await ravi.call("updateDeliveryStatus", {deliveryId: offer.id, action: "pickedUp"});
    const code = await handoverCode(orderId);
    const attempt = (otp: string) =>
      ravi.call("updateDeliveryStatus", {deliveryId: offer.id, action: "deliver", otp});

    for (let tries = 0; tries < 5; tries++) {
      await expect(attempt(wrongCodeFor(code))).rejects.toMatchObject({
        code: "functions/invalid-argument",
      });
    }
    await expect(attempt(code)).rejects.toMatchObject({
      code: "functions/resource-exhausted",
    });
    expect((await order(orderId).get()).get("status")).toBe("outForDelivery");
  });

  it("keeps the steps in order", async () => {
    await addPartner("ravi", 0.4);
    const orderId = await placeOrder();
    const offer = await offeredDelivery(orderId);
    const act = (action: string, otp?: string) =>
      ravi.call("updateDeliveryStatus", {deliveryId: offer.id, action, otp});
    const refused = {code: "functions/failed-precondition"};

    await expect(act("pickedUp")).rejects.toMatchObject(refused);
    await expect(act("deliver", await handoverCode(orderId))).rejects.toMatchObject(refused);
    await act("accept");
    await expect(act("accept")).rejects.toMatchObject(refused);
    await expect(act("reject")).rejects.toMatchObject(refused);
    await expect(act("deliver", await handoverCode(orderId))).rejects.toMatchObject(refused);
  });

  it("is closed to everyone but the assigned partner", async () => {
    await addPartner("ravi", 0.4);
    const orderId = await placeOrder();
    const offer = await offeredDelivery(orderId);
    const request = {deliveryId: offer.id, action: "accept"};

    await expect(meena.call("updateDeliveryStatus", request)).rejects.toMatchObject({
      code: "functions/not-found",
    });
    await expect(customer.call("updateDeliveryStatus", request)).rejects.toMatchObject({
      code: "functions/not-found",
    });
    await expect(
      ravi.call("updateDeliveryStatus", {deliveryId: offer.id, action: "delivered"}),
    ).rejects.toMatchObject({code: "functions/invalid-argument"});
    await expect(
      ravi.call("updateDeliveryStatus", {deliveryId: offer.id, action: "deliver", otp: "12"}),
    ).rejects.toMatchObject({code: "functions/invalid-argument"});
  });

  it("frees the partner when the order has been cancelled", async () => {
    await addPartner("ravi", 0.4);
    const orderId = await placeOrder();
    const offer = await offeredDelivery(orderId);
    await order(orderId).update({status: "cancelled"});

    expect(
      await refusal(
        ravi.call("updateDeliveryStatus", {deliveryId: offer.id, action: "accept"}),
      ),
    ).toEqual({
      code: "functions/failed-precondition",
      message: "This order was cancelled.",
    });
    expect((await delivery(offer.id).get()).get("status")).toBe("cancelled");
    expect((await partner("ravi").get()).get("activeDeliveryId")).toBeUndefined();
  });
});

describe("setPartnerOnline", () => {
  const here = {lat: STORE.lat, lng: STORE.lng};

  it("puts an approved partner on duty and offers them the oldest waiting order", async () => {
    const waiting = await placeOrder();
    await addPartner("ravi", 0.4, {isOnline: false, currentLocation: null});

    const result = await ravi.call("setPartnerOnline", {online: true, ...here});

    expect(result).toEqual({online: true});
    const self = await partner("ravi").get();
    expect(self.get("isOnline")).toBe(true);
    expect(self.get("currentLocation").latitude).toBe(STORE.lat);
    expect((await offeredDelivery(waiting, "ravi")).get("status")).toBe("assigned");
  });

  it("refuses a partner whose documents are not approved", async () => {
    await addPartner("ravi", 0.4, {isOnline: false, kycStatus: "pending"});

    await expect(
      ravi.call("setPartnerOnline", {online: true, ...here}),
    ).rejects.toMatchObject({code: "functions/failed-precondition"});
    expect((await partner("ravi").get()).get("isOnline")).toBe(false);
  });

  it("needs a location to go on duty, and a registered partner", async () => {
    await addPartner("ravi", 0.4, {isOnline: false});

    await expect(ravi.call("setPartnerOnline", {online: true})).rejects.toMatchObject({
      code: "functions/invalid-argument",
    });
    await expect(
      meena.call("setPartnerOnline", {online: true, ...here}),
    ).rejects.toMatchObject({code: "functions/not-found"});
  });

  it("hands back an unanswered offer when the partner goes off duty", async () => {
    await addPartner("ravi", 0.4);
    await addPartner("meena", 1.5);
    const orderId = await placeOrder();
    const offer = await offeredDelivery(orderId, "ravi");

    await ravi.call("setPartnerOnline", {online: false});

    expect((await partner("ravi").get()).get("isOnline")).toBe(false);
    expect((await delivery(offer.id).get()).get("status")).toBe("rejected");
    expect((await offeredDelivery(orderId, "meena")).get("status")).toBe("assigned");
  });

  it("lets a partner go off duty and still finish an accepted delivery", async () => {
    await addPartner("ravi", 0.4);
    const orderId = await placeOrder();
    const offer = await offeredDelivery(orderId);
    await ravi.call("updateDeliveryStatus", {deliveryId: offer.id, action: "accept"});

    await ravi.call("setPartnerOnline", {online: false});

    expect((await delivery(offer.id).get()).get("status")).toBe("accepted");
    expect((await order(orderId).get()).get("deliveryPartnerId")).toBe("ravi");
  });
});

describe("requestWithdrawal", () => {
  const bank = {accountHolder: "Ravi Kumar", accountNumber: "1234567890", ifsc: "SBIN0001234"};

  it("moves the amount out of the balance into a payout request", async () => {
    await addPartner("ravi", 0.4, {balance: 500, bank});

    const result = await ravi.call<{withdrawalId: string; balance: number}>(
      "requestWithdrawal",
      {amount: 300},
    );

    expect(result.balance).toBe(200);
    expect((await partner("ravi").get()).get("balance")).toBe(200);
    const request = await adminDb.doc(`withdrawals/${result.withdrawalId}`).get();
    expect(request.data()).toMatchObject({
      partnerId: "ravi",
      partnerName: "Ravi",
      amount: 300,
      status: "requested",
      bank,
    });
  });

  it("refuses more than the balance, and amounts that are not whole rupees", async () => {
    await addPartner("ravi", 0.4, {balance: 500, bank});

    await expect(ravi.call("requestWithdrawal", {amount: 501})).rejects.toMatchObject({
      code: "functions/failed-precondition",
    });
    for (const amount of [0, -5, 10.5, "100"]) {
      await expect(ravi.call("requestWithdrawal", {amount})).rejects.toMatchObject({
        code: "functions/invalid-argument",
      });
    }
    expect((await partner("ravi").get()).get("balance")).toBe(500);
    expect((await adminDb.collection("withdrawals").get()).size).toBe(0);
  });

  it("needs bank details on file", async () => {
    await addPartner("ravi", 0.4, {balance: 500});

    await expect(ravi.call("requestWithdrawal", {amount: 100})).rejects.toMatchObject({
      code: "functions/failed-precondition",
    });
  });
});
