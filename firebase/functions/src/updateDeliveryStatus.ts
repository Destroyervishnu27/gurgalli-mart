import {FieldValue} from "firebase-admin/firestore";
import {HttpsError, onCall} from "firebase-functions/v2/https";

import {requireAuth} from "./lib/auth";
import {offerOrder, offerWaitingOrders, partnerRef} from "./lib/delivery";
import {db, isDocId, userRef} from "./lib/firestore";
import {notify} from "./lib/notify";

/** Wrong handover codes allowed before the delivery needs support. */
const MAX_CODE_ATTEMPTS = 5;

const ACTIONS = ["accept", "reject", "pickedUp", "deliver"] as const;
type Action = (typeof ACTIONS)[number];

type Outcome =
  | {kind: "done"; status: string}
  | {kind: "orderCancelled"}
  | {kind: "wrongCode"; triesLeft: number}
  | {kind: "locked"};

/**
 * The one way a delivery partner moves their delivery forward.
 *
 * Request: { deliveryId, action, otp? } where action is
 * - "accept" / "reject": answer an offer. A rejected order is offered to
 *   the next nearest free partner.
 * - "pickedUp": the partner has collected the order from the store; the
 *   order becomes "out for delivery".
 * - "deliver": needs `otp`, the handover code only the buyer can see. It
 *   marks the order delivered, records the cash as collected, and credits
 *   the partner's earning.
 */
export const updateDeliveryStatus = onCall(async (request) => {
  const uid = requireAuth(request);
  const data = (request.data ?? {}) as Record<string, unknown>;
  const {deliveryId, otp} = data;
  const action = data.action as Action;

  if (!isDocId(deliveryId) || !ACTIONS.includes(action)) {
    throw new HttpsError("invalid-argument", "Send a deliveryId and an action.");
  }
  if (action === "deliver" && (typeof otp !== "string" || !/^\d{4}$/.test(otp))) {
    throw new HttpsError("invalid-argument", "Enter the 4-digit delivery code.");
  }

  const deliveryRef = db.collection("deliveries").doc(deliveryId);
  const self = partnerRef(uid);
  let orderId = "";
  let buyerId: unknown;
  let partnerName = "";

  const outcome = await db.runTransaction<Outcome>(async (transaction) => {
    const delivery = await transaction.get(deliveryRef);
    if (!delivery.exists || delivery.get("partnerId") !== uid) {
      throw new HttpsError("not-found", "Delivery not found.");
    }
    orderId = delivery.get("orderId");
    buyerId = delivery.get("userId");
    partnerName = delivery.get("partnerName") ?? "";
    const orderRef = db.collection("orders").doc(orderId);
    const order = await transaction.get(orderRef);
    const status: string = delivery.get("status");
    const orderStatus: unknown = order.get("status");

    const requireStatus = (expected: string): void => {
      if (status !== expected) {
        throw new HttpsError(
          "failed-precondition",
          "This delivery has already moved on.",
        );
      }
    };
    const open = ["assigned", "accepted", "pickedUp"].includes(status);

    // An order cancelled while a partner holds it frees the partner.
    if (open && (orderStatus === "cancelled" || orderStatus === "refunded")) {
      transaction.update(deliveryRef, {status: "cancelled"});
      transaction.update(self, {activeDeliveryId: FieldValue.delete()});
      return {kind: "orderCancelled"};
    }

    switch (action) {
      case "accept":
        requireStatus("assigned");
        transaction.update(deliveryRef, {
          status: "accepted",
          acceptedAt: FieldValue.serverTimestamp(),
        });
        return {kind: "done", status: "accepted"};

      case "reject":
        requireStatus("assigned");
        transaction.update(deliveryRef, {
          status: "rejected",
          rejectedAt: FieldValue.serverTimestamp(),
        });
        transaction.update(orderRef, {
          deliveryPartnerId: FieldValue.delete(),
          deliveryId: FieldValue.delete(),
          awaitingPartner: true,
          declinedBy: FieldValue.arrayUnion(uid),
        });
        transaction.update(self, {activeDeliveryId: FieldValue.delete()});
        return {kind: "done", status: "rejected"};

      case "pickedUp":
        requireStatus("accepted");
        transaction.update(deliveryRef, {
          status: "pickedUp",
          pickedUpAt: FieldValue.serverTimestamp(),
        });
        if (orderStatus === "confirmed" || orderStatus === "packed") {
          transaction.update(orderRef, {status: "outForDelivery"});
        }
        return {kind: "done", status: "pickedUp"};

      case "deliver": {
        requireStatus("pickedUp");
        const secretRef = orderRef.collection("private").doc("delivery");
        const secret = await transaction.get(secretRef);
        const paymentId: unknown = order.get("paymentId");
        const paymentRef = isDocId(paymentId)
          ? db.collection("payments").doc(paymentId)
          : null;
        const payment = paymentRef ? await transaction.get(paymentRef) : null;

        const attempts: unknown = secret.get("otpAttempts");
        const used = typeof attempts === "number" ? attempts : 0;
        if (used >= MAX_CODE_ATTEMPTS) return {kind: "locked"};
        if (secret.get("otp") !== otp) {
          transaction.set(
            secretRef,
            {otpAttempts: FieldValue.increment(1)},
            {merge: true},
          );
          return {kind: "wrongCode", triesLeft: MAX_CODE_ATTEMPTS - used - 1};
        }

        const earning: unknown = delivery.get("earning");
        const cash: unknown = delivery.get("cashToCollect");
        transaction.update(deliveryRef, {
          status: "delivered",
          deliveredAt: FieldValue.serverTimestamp(),
        });
        transaction.update(orderRef, {
          status: "delivered",
          deliveredAt: FieldValue.serverTimestamp(),
        });
        if (paymentRef && payment?.exists && payment.get("status") === "pending") {
          // Cash on Delivery: the partner has the money now.
          transaction.update(paymentRef, {
            status: "success",
            collectedBy: uid,
            collectedAt: FieldValue.serverTimestamp(),
          });
        }
        transaction.update(self, {
          activeDeliveryId: FieldValue.delete(),
          balance: FieldValue.increment(typeof earning === "number" ? earning : 0),
          cashInHand: FieldValue.increment(typeof cash === "number" ? cash : 0),
          deliveredCount: FieldValue.increment(1),
        });
        return {kind: "done", status: "delivered"};
      }
    }
  });

  switch (outcome.kind) {
    case "orderCancelled":
      await offerWaitingOrders();
      throw new HttpsError("failed-precondition", "This order was cancelled.");
    case "locked":
      throw new HttpsError(
        "resource-exhausted",
        "Too many wrong codes. Please contact support.",
      );
    case "wrongCode":
      throw new HttpsError(
        "invalid-argument",
        outcome.triesLeft > 0
          ? `That code is not correct. ${outcome.triesLeft} ${
              outcome.triesLeft === 1 ? "try" : "tries"
            } left.`
          : "That code is not correct. Please contact support.",
      );
  }

  if (outcome.status === "accepted" && isDocId(buyerId)) {
    await notify(userRef(buyerId), {
      title: "Delivery partner assigned",
      body: `${partnerName || "A delivery partner"} will bring your order.`,
      data: {type: "deliveryAccepted", orderId, deliveryId},
    });
  } else if (outcome.status === "rejected") {
    await offerOrder(db.collection("orders").doc(orderId));
  } else if (outcome.status === "delivered") {
    await offerWaitingOrders();
  }
  return {deliveryId, status: outcome.status};
});
