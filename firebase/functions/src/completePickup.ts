import {FieldValue} from "firebase-admin/firestore";
import {HttpsError, onCall} from "firebase-functions/v2/https";

import {requireAdmin} from "./lib/auth";
import {db, isDocId} from "./lib/firestore";

/** Wrong handover codes allowed before the order needs a closer look. */
const MAX_CODE_ATTEMPTS = 5;

type Outcome =
  | {kind: "done"}
  | {kind: "wrongCode"; triesLeft: number}
  | {kind: "locked"};

/**
 * Admin-only. Hands a Pickup Point order to the buyer at the counter.
 *
 * Request: { orderId, otp }, where `otp` is the 4-digit code the buyer
 * shows from their app. It marks the order collected and the cash as
 * taken. This is the counter's version of a delivery partner's "deliver".
 */
export const completePickup = onCall(async (request) => {
  const adminUid = requireAdmin(request);
  const {orderId, otp} = (request.data ?? {}) as Record<string, unknown>;
  if (!isDocId(orderId)) {
    throw new HttpsError("invalid-argument", "Send the orderId.");
  }
  if (typeof otp !== "string" || !/^\d{4}$/.test(otp)) {
    throw new HttpsError("invalid-argument", "Enter the 4-digit pickup code.");
  }

  const orderRef = db.collection("orders").doc(orderId);
  const outcome = await db.runTransaction<Outcome>(async (transaction) => {
    const order = await transaction.get(orderRef);
    if (!order.exists) throw new HttpsError("not-found", "Order not found.");
    if (order.get("fulfilmentType") !== "pickupPoint") {
      throw new HttpsError(
        "failed-precondition",
        "This is a delivery order. The delivery partner completes it.",
      );
    }
    const status: unknown = order.get("status");
    if (status !== "confirmed" && status !== "packed" && status !== "outForDelivery") {
      throw new HttpsError("failed-precondition", "This order is already closed.");
    }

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

    transaction.update(orderRef, {
      status: "delivered",
      deliveredAt: FieldValue.serverTimestamp(),
    });
    if (paymentRef && payment?.exists && payment.get("status") === "pending") {
      transaction.update(paymentRef, {
        status: "success",
        collectedBy: adminUid,
        collectedAt: FieldValue.serverTimestamp(),
      });
    }
    return {kind: "done"};
  });

  if (outcome.kind === "locked") {
    throw new HttpsError(
      "failed-precondition",
      "Too many wrong codes for this order. Check who is collecting it.",
    );
  }
  if (outcome.kind === "wrongCode") {
    throw new HttpsError(
      "invalid-argument",
      outcome.triesLeft > 0
        ? `That code is not correct. ${outcome.triesLeft} ${
            outcome.triesLeft === 1 ? "try" : "tries"
          } left.`
        : "That code is not correct.",
    );
  }
  return {orderId, status: "delivered"};
});
