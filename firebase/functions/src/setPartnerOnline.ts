import {FieldValue, GeoPoint} from "firebase-admin/firestore";
import {HttpsError, onCall} from "firebase-functions/v2/https";

import {requireAuth} from "./lib/auth";
import {offerOrder, offerWaitingOrders, partnerRef} from "./lib/delivery";
import {db} from "./lib/firestore";
import {isValidCoordinate} from "./lib/geo";

/**
 * The delivery partner's duty toggle.
 *
 * Request: { online, lat?, lng? }. Going on duty needs an approved partner
 * and their current location, and at once offers them the oldest order
 * waiting for a partner. Going off duty hands back an offer they have not
 * answered; a delivery they have accepted stays theirs to finish.
 */
export const setPartnerOnline = onCall(async (request) => {
  const uid = requireAuth(request);
  const data = (request.data ?? {}) as Record<string, unknown>;
  const {online, lat, lng} = data;
  if (typeof online !== "boolean") {
    throw new HttpsError("invalid-argument", "Send online: true or false.");
  }
  if (online && !isValidCoordinate(lat, lng)) {
    throw new HttpsError(
      "invalid-argument",
      "Your location is needed to go on duty.",
    );
  }

  const self = partnerRef(uid);
  const handedBack = await db.runTransaction(async (transaction) => {
    const partner = await transaction.get(self);
    if (!partner.exists) {
      throw new HttpsError("not-found", "Register as a delivery partner first.");
    }
    if (online) {
      if (partner.get("kycStatus") !== "approved") {
        throw new HttpsError(
          "failed-precondition",
          "Your documents have not been approved yet.",
        );
      }
      transaction.update(self, {
        isOnline: true,
        currentLocation: new GeoPoint(lat as number, lng as number),
      });
      return null;
    }

    const activeId: unknown = partner.get("activeDeliveryId");
    const deliveryRef =
      typeof activeId === "string" && activeId !== ""
        ? db.collection("deliveries").doc(activeId)
        : null;
    const delivery = deliveryRef ? await transaction.get(deliveryRef) : null;
    transaction.update(self, {isOnline: false});
    if (!deliveryRef || delivery?.get("status") !== "assigned") return null;

    const orderRef = db.collection("orders").doc(delivery.get("orderId"));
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
    return orderRef;
  });

  if (online) {
    await offerWaitingOrders();
  } else if (handedBack) {
    await offerOrder(handedBack);
  }
  return {online};
});
