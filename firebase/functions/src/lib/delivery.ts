import {
  DocumentReference,
  DocumentSnapshot,
  FieldValue,
} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";

import {deliveryEarning, parsePayRates} from "./earnings";
import {db, isDocId, userRef} from "./firestore";
import {haversineKm, isValidCoordinate, parseZone} from "./geo";
import {notify} from "./notify";
import {round2} from "./pricing";

export const partnerRef = (partnerId: string): DocumentReference =>
  db.collection("deliveryPartners").doc(partnerId);

/** Most waiting orders looked at in one pass. */
const MAX_WAITING_ORDERS = 20;

/** A confirmed home-delivery order that no partner is holding. */
function isWaitingForPartner(order: DocumentSnapshot): boolean {
  const status: unknown = order.get("status");
  return (
    order.exists &&
    order.get("awaitingPartner") === true &&
    order.get("fulfilmentType") !== "pickupPoint" &&
    (status === "confirmed" || status === "packed")
  );
}

/** An approved partner who is on duty and not already holding an order. */
function isFree(partner: DocumentSnapshot): boolean {
  return (
    partner.exists &&
    partner.get("kycStatus") === "approved" &&
    partner.get("isOnline") === true &&
    !partner.get("activeDeliveryId")
  );
}

function addressLine(address: Record<string, unknown> | undefined): string {
  if (!address) return "";
  return [address.line1, address.line2, address.landmark, address.city, address.pincode]
    .filter((part): part is string => typeof part === "string" && part.trim() !== "")
    .join(", ");
}

/**
 * Offers a waiting order to the free partner nearest its store, skipping
 * anyone who has already turned it down. A partner holds one order at a
 * time. Returns true if someone was offered it; if nobody is free the order
 * stays waiting.
 */
export async function offerOrder(orderRef: DocumentReference): Promise<boolean> {
  const order = await orderRef.get();
  if (!isWaitingForPartner(order)) return false;

  const zoneId: unknown = order.get("zoneId");
  const zoneDoc = isDocId(zoneId)
    ? await db.collection("zones").doc(zoneId).get()
    : null;
  const zone = zoneDoc?.exists ? parseZone(zoneDoc.id, zoneDoc.data() ?? {}) : null;
  if (!zoneDoc || !zone) {
    logger.error("Order has no usable zone", {order: orderRef.id});
    return false;
  }

  const declined: unknown = order.get("declinedBy");
  const declinedBy = new Set(Array.isArray(declined) ? declined : []);
  const partners = await db
    .collection("deliveryPartners")
    .where("kycStatus", "==", "approved")
    .where("isOnline", "==", true)
    .get();
  const candidates = partners.docs
    .filter((partner) => isFree(partner) && !declinedBy.has(partner.id))
    .map((partner) => {
      const location = partner.get("currentLocation");
      return {
        ref: partner.ref,
        km: isValidCoordinate(location?.latitude, location?.longitude)
          ? haversineKm(
              location.latitude,
              location.longitude,
              zone.centerLat,
              zone.centerLng,
            )
          : null,
      };
    })
    .filter((candidate): candidate is {ref: DocumentReference; km: number} =>
      candidate.km !== null,
    )
    .sort((a, b) => a.km - b.km);
  if (candidates.length === 0) {
    logger.warn("No delivery partner free", {order: orderRef.id});
    return false;
  }

  const userId: unknown = order.get("userId");
  const buyer = isDocId(userId) ? await userRef(userId).get() : null;
  const address = order.get("address") as Record<string, unknown> | undefined;
  const dropLat = address?.lat;
  const dropLng = address?.lng;
  const distanceKm = isValidCoordinate(dropLat, dropLng)
    ? round2(
        haversineKm(
          zone.centerLat,
          zone.centerLng,
          dropLat as number,
          dropLng as number,
        ),
      )
    : 0;
  const rates = parsePayRates(
    (await db.collection("settings").doc("delivery").get()).data(),
  );
  const items: unknown = order.get("items");
  const itemCount = Array.isArray(items)
    ? items.reduce((sum, item) => sum + (typeof item?.qty === "number" ? item.qty : 0), 0)
    : 0;
  const grandTotal: unknown = order.get("totals.grandTotal");

  for (const candidate of candidates) {
    const deliveryRef = db.collection("deliveries").doc();
    const outcome = await db.runTransaction(async (transaction) => {
      const [freshOrder, partner] = await transaction.getAll(
        orderRef,
        candidate.ref,
      );
      if (!isWaitingForPartner(freshOrder)) return "taken";
      if (!isFree(partner)) return "busy";

      transaction.set(deliveryRef, {
        orderId: orderRef.id,
        partnerId: partner.id,
        userId: userId ?? null,
        partnerName: partner.get("name") ?? "",
        partnerPhone: partner.get("phone") ?? "",
        status: "assigned",
        earning: deliveryEarning(rates, distanceKm),
        distanceKm,
        // Version 1 is Cash on Delivery only: the partner collects the bill.
        cashToCollect: typeof grandTotal === "number" ? grandTotal : 0,
        itemCount,
        storeName: zone.name,
        storeAddress: zoneDoc.get("storeAddress") ?? "",
        storeLat: zone.centerLat,
        storeLng: zone.centerLng,
        dropAddress: addressLine(address),
        dropLat: dropLat ?? null,
        dropLng: dropLng ?? null,
        customerName: buyer?.get("name") ?? "",
        customerPhone: buyer?.get("phone") ?? "",
        deliveredAt: null,
        createdAt: FieldValue.serverTimestamp(),
      });
      transaction.update(orderRef, {
        deliveryPartnerId: partner.id,
        deliveryId: deliveryRef.id,
        awaitingPartner: false,
      });
      transaction.update(candidate.ref, {activeDeliveryId: deliveryRef.id});
      return "offered";
    });

    if (outcome === "taken") return false;
    if (outcome === "offered") {
      await notify(candidate.ref, {
        title: "New delivery request",
        body: "Open the app to accept this order.",
        data: {
          type: "deliveryRequest",
          orderId: orderRef.id,
          deliveryId: deliveryRef.id,
        },
      });
      return true;
    }
  }
  logger.warn("No delivery partner free", {order: orderRef.id});
  return false;
}

/**
 * Offers the orders that are waiting for a partner, oldest first. Called
 * whenever a partner becomes free: on going on duty, and after finishing a
 * delivery.
 */
export async function offerWaitingOrders(): Promise<void> {
  const waiting = await db
    .collection("orders")
    .where("awaitingPartner", "==", true)
    .get();
  const oldestFirst = waiting.docs
    .sort(
      (a, b) =>
        (a.get("createdAt")?.toMillis?.() ?? 0) -
        (b.get("createdAt")?.toMillis?.() ?? 0),
    )
    .slice(0, MAX_WAITING_ORDERS);
  for (const order of oldestFirst) {
    await offerOrder(order.ref);
  }
}
