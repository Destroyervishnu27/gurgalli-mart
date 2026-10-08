import {DocumentReference, FieldValue} from "firebase-admin/firestore";
import {HttpsError, onCall} from "firebase-functions/v2/https";

import {requireAdmin} from "./lib/auth";
import {offerWaitingOrders, partnerRef} from "./lib/delivery";
import {db, isDocId, productRef} from "./lib/firestore";
import {notify} from "./lib/notify";

/** Statuses an order can still be cancelled from. */
const CANCELLABLE = ["placed", "confirmed", "packed", "outForDelivery"];

/**
 * Admin-only. Cancels an order that has not been delivered.
 *
 * Request: { orderId, reason }. The reason is shown to the buyer. The
 * stock the order reserved goes back on the shelf, the unpaid Cash on
 * Delivery payment is closed, and a delivery partner holding the order is
 * freed and told. A delivered order is not cancelled: refund it instead.
 */
export const cancelOrder = onCall(async (request) => {
  const adminUid = requireAdmin(request);
  const {orderId, reason} = (request.data ?? {}) as Record<string, unknown>;
  if (!isDocId(orderId)) {
    throw new HttpsError("invalid-argument", "Send the orderId.");
  }
  if (typeof reason !== "string" || reason.trim() === "") {
    throw new HttpsError("invalid-argument", "Give a reason for cancelling.");
  }

  const orderRef = db.collection("orders").doc(orderId);
  const freed = await db.runTransaction(async (transaction) => {
    const order = await transaction.get(orderRef);
    if (!order.exists) throw new HttpsError("not-found", "Order not found.");
    const status: string = order.get("status");
    if (!CANCELLABLE.includes(status)) {
      throw new HttpsError(
        "failed-precondition",
        status === "delivered"
          ? "A delivered order cannot be cancelled. Refund it instead."
          : "This order is already closed.",
      );
    }

    const deliveryId: unknown = order.get("deliveryId");
    const deliveryRef = isDocId(deliveryId)
      ? db.collection("deliveries").doc(deliveryId)
      : null;
    const delivery = deliveryRef ? await transaction.get(deliveryRef) : null;
    const paymentId: unknown = order.get("paymentId");
    const paymentRef = isDocId(paymentId)
      ? db.collection("payments").doc(paymentId)
      : null;
    const payment = paymentRef ? await transaction.get(paymentRef) : null;

    // Stock is reserved when the order is confirmed, so an order still
    // "placed" has none to give back.
    const items: unknown = order.get("items");
    if (status !== "placed" && Array.isArray(items)) {
      for (const item of items) {
        if (isDocId(item?.productId) && typeof item?.qty === "number") {
          transaction.update(productRef(item.productId), {
            stock: FieldValue.increment(item.qty),
          });
        }
      }
    }

    transaction.update(orderRef, {
      status: "cancelled",
      cancelReason: "cancelled-by-admin",
      cancelMessage: reason.trim(),
      cancelledBy: adminUid,
      cancelledAt: FieldValue.serverTimestamp(),
      awaitingPartner: false,
    });
    if (paymentRef && payment?.exists && payment.get("status") === "pending") {
      transaction.update(paymentRef, {status: "failed"});
    }

    let holder: DocumentReference | null = null;
    const held: unknown = delivery?.get("status");
    if (
      deliveryRef &&
      (held === "assigned" || held === "accepted" || held === "pickedUp")
    ) {
      transaction.update(deliveryRef, {status: "cancelled"});
      const partnerId: unknown = delivery?.get("partnerId");
      if (isDocId(partnerId)) {
        holder = partnerRef(partnerId);
        transaction.update(holder, {activeDeliveryId: FieldValue.delete()});
      }
    }
    return holder;
  });

  if (freed) {
    await notify(freed, {
      title: "Order cancelled",
      body: "The order you were delivering has been cancelled.",
      data: {type: "deliveryCancelled", orderId},
    });
    await offerWaitingOrders();
  }
  return {orderId, status: "cancelled"};
});
