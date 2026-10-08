import {HttpsError, onCall} from "firebase-functions/v2/https";

import {requireAdmin} from "./lib/auth";
import {assignOrderTo, AssignmentRefused, partnerRef} from "./lib/delivery";
import {db, isDocId} from "./lib/firestore";

/**
 * Admin-only. Gives a home-delivery order to a chosen delivery partner, or
 * moves it from one partner to another before it has left the store.
 *
 * Request: { orderId, partnerId }. The partner must be approved and not
 * holding another order; they do not have to be on duty. They still accept
 * the order in their app, as with any offer.
 */
export const assignDelivery = onCall(async (request) => {
  requireAdmin(request);
  const {orderId, partnerId} = (request.data ?? {}) as Record<string, unknown>;
  if (!isDocId(orderId) || !isDocId(partnerId)) {
    throw new HttpsError("invalid-argument", "Send an orderId and a partnerId.");
  }

  try {
    const deliveryId = await assignOrderTo(
      db.collection("orders").doc(orderId),
      partnerRef(partnerId),
    );
    return {orderId, partnerId, deliveryId};
  } catch (error) {
    if (error instanceof AssignmentRefused) {
      throw new HttpsError("failed-precondition", error.message);
    }
    throw error;
  }
});
