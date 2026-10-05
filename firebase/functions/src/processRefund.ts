import {FieldValue} from "firebase-admin/firestore";
import {HttpsError, onCall} from "firebase-functions/v2/https";

import {requireAdmin} from "./lib/auth";
import {db, isDocId} from "./lib/firestore";
import {round2} from "./lib/pricing";

/**
 * Sends the money back through the payment gateway and returns the gateway's
 * refund id.
 *
 * No gateway is integrated yet (it is chosen and wired up with checkout in
 * Phase 3), so refunding an order that was paid online is refused rather
 * than being marked refunded without any money moving.
 */
async function refundThroughGateway(): Promise<string> {
  throw new HttpsError(
    "unimplemented",
    "Online refunds need the payment gateway integration, which is not built yet.",
  );
}

/**
 * Admin-only. Refunds an order and updates the order and payment records.
 *
 * Request: { orderId, reason, amount? } (amount defaults to the full total).
 */
export const processRefund = onCall(async (request) => {
  const adminUid = requireAdmin(request);
  const data = (request.data ?? {}) as Record<string, unknown>;
  const {orderId, reason} = data;

  if (!isDocId(orderId)) {
    throw new HttpsError("invalid-argument", "Send the orderId.");
  }
  if (typeof reason !== "string" || reason.trim() === "") {
    throw new HttpsError("invalid-argument", "Give a reason for the refund.");
  }

  const orderRef = db.collection("orders").doc(orderId);
  return db.runTransaction(async (transaction) => {
    const order = await transaction.get(orderRef);
    if (!order.exists) throw new HttpsError("not-found", "Order not found.");
    if (order.get("status") === "refunded") {
      throw new HttpsError("failed-precondition", "Already refunded.");
    }
    const grandTotal: unknown = order.get("totals.grandTotal");
    if (typeof grandTotal !== "number" || !(grandTotal > 0)) {
      throw new HttpsError(
        "failed-precondition",
        "This order has no confirmed total to refund.",
      );
    }
    const amount = round2((data.amount as number | undefined) ?? grandTotal);
    if (!(amount > 0) || amount > grandTotal) {
      throw new HttpsError(
        "invalid-argument",
        "amount must be more than zero and no more than the order total.",
      );
    }

    const paymentId: unknown = order.get("paymentId");
    const paymentRef = isDocId(paymentId)
      ? db.collection("payments").doc(paymentId)
      : null;
    const payment = paymentRef ? await transaction.get(paymentRef) : null;
    const paidOnline =
      payment?.exists === true &&
      payment.get("status") === "success" &&
      payment.get("method") !== "cod";

    const gatewayRefundId = paidOnline ? await refundThroughGateway() : null;

    transaction.update(orderRef, {
      status: "refunded",
      refund: {
        amount,
        reason: reason.trim(),
        by: adminUid,
        at: FieldValue.serverTimestamp(),
        gatewayRefundId,
      },
    });
    if (paymentRef && payment?.exists) {
      transaction.update(paymentRef, {status: "refunded"});
    }
    return {orderId, status: "refunded", amount, gatewayRefundId};
  });
});
