import {
  DocumentData,
  DocumentReference,
  DocumentSnapshot,
  FieldValue,
} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";

import {deliveryEarning, parsePayRates} from "./earnings";
import {db, isDocId, userRef} from "./firestore";
import {haversineKm, isValidCoordinate, parseZone, Zone} from "./geo";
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

/** An approved partner who is not already holding an order. */
function canTakeOrder(partner: DocumentSnapshot): boolean {
  return (
    partner.exists &&
    partner.get("kycStatus") === "approved" &&
    !partner.get("activeDeliveryId")
  );
}

/** Free to be offered an order: able to take one, and on duty. */
const isFree = (partner: DocumentSnapshot): boolean =>
  canTakeOrder(partner) && partner.get("isOnline") === true;

function addressLine(address: Record<string, unknown> | undefined): string {
  if (!address) return "";
  return [address.line1, address.line2, address.landmark, address.city, address.pincode]
    .filter((part): part is string => typeof part === "string" && part.trim() !== "")
    .join(", ");
}

/** What a delivery document says about its order, whoever carries it. */
interface OfferDetails {
  zone: Zone;
  /** Everything on the delivery document except the partner and status. */
  fields: DocumentData;
}

/** Works out the job an order is for a partner: the trip, pay, and cash. */
async function describeOrder(order: DocumentSnapshot): Promise<OfferDetails | null> {
  const zoneId: unknown = order.get("zoneId");
  const zoneDoc = isDocId(zoneId)
    ? await db.collection("zones").doc(zoneId).get()
    : null;
  const zone = zoneDoc?.exists ? parseZone(zoneDoc.id, zoneDoc.data() ?? {}) : null;
  if (!zoneDoc || !zone) {
    logger.error("Order has no usable zone", {order: order.id});
    return null;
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

  return {
    zone,
    fields: {
      orderId: order.id,
      userId: userId ?? null,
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
      // A wholesaler signs up with a business name, not a personal one.
      customerName: buyer?.get("name") || buyer?.get("businessName") || "",
      customerPhone: buyer?.get("phone") ?? "",
      deliveredAt: null,
    },
  };
}

/** The delivery document for [partner] carrying the job in [details]. */
function deliveryFor(details: OfferDetails, partner: DocumentSnapshot): DocumentData {
  return {
    ...details.fields,
    partnerId: partner.id,
    partnerName: partner.get("name") ?? "",
    partnerPhone: partner.get("phone") ?? "",
    status: "assigned",
    createdAt: FieldValue.serverTimestamp(),
  };
}

async function notifyOffer(
  partner: DocumentReference,
  orderId: string,
  deliveryId: string,
): Promise<void> {
  await notify(partner, {
    title: "New delivery request",
    body: "Open the app to accept this order.",
    data: {type: "deliveryRequest", orderId, deliveryId},
  });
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
  const details = await describeOrder(order);
  if (!details) return false;
  const {zone} = details;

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

  for (const candidate of candidates) {
    const deliveryRef = db.collection("deliveries").doc();
    const outcome = await db.runTransaction(async (transaction) => {
      const [freshOrder, partner] = await transaction.getAll(
        orderRef,
        candidate.ref,
      );
      if (!isWaitingForPartner(freshOrder)) return "taken";
      if (!isFree(partner)) return "busy";

      transaction.set(deliveryRef, deliveryFor(details, partner));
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
      await notifyOffer(candidate.ref, orderRef.id, deliveryRef.id);
      return true;
    }
  }
  logger.warn("No delivery partner free", {order: orderRef.id});
  return false;
}

/** Why an admin's assignment could not be made, in the admin's words. */
export class AssignmentRefused extends Error {}

/**
 * Gives an order to the partner an admin chose, whether or not they are on
 * duty or turned it down before. If another partner holds the order and has
 * not collected it yet, it is taken from them. Throws [AssignmentRefused]
 * with the reason if it cannot be done.
 */
export async function assignOrderTo(
  orderRef: DocumentReference,
  chosen: DocumentReference,
): Promise<string> {
  const order = await orderRef.get();
  if (!order.exists) throw new AssignmentRefused("Order not found.");
  const details = await describeOrder(order);
  if (!details) {
    throw new AssignmentRefused("This order has no delivery zone.");
  }

  const deliveryRef = db.collection("deliveries").doc();
  const previous = await db.runTransaction(async (transaction) => {
    const [freshOrder, partner] = await transaction.getAll(orderRef, chosen);
    const status: unknown = freshOrder.get("status");
    if (freshOrder.get("fulfilmentType") === "pickupPoint") {
      throw new AssignmentRefused("A pickup order needs no delivery partner.");
    }
    if (status !== "confirmed" && status !== "packed") {
      throw new AssignmentRefused(
        "Only an order that has not left the store can be assigned.",
      );
    }
    if (!partner.exists) throw new AssignmentRefused("Partner not found.");
    if (freshOrder.get("deliveryPartnerId") === partner.id) {
      throw new AssignmentRefused("That partner already has this order.");
    }
    if (partner.get("kycStatus") !== "approved") {
      throw new AssignmentRefused("That partner is not approved.");
    }
    if (!canTakeOrder(partner)) {
      throw new AssignmentRefused("That partner is busy with another order.");
    }

    // Take it from whoever holds it now.
    const currentId: unknown = freshOrder.get("deliveryId");
    const currentRef = isDocId(currentId)
      ? db.collection("deliveries").doc(currentId)
      : null;
    const current = currentRef ? await transaction.get(currentRef) : null;
    let previousPartner: DocumentReference | null = null;
    if (currentRef && current?.exists) {
      const held: unknown = current.get("status");
      if (held === "assigned" || held === "accepted") {
        const holder: unknown = current.get("partnerId");
        transaction.update(currentRef, {status: "cancelled"});
        if (isDocId(holder)) {
          previousPartner = partnerRef(holder);
          transaction.update(previousPartner, {
            activeDeliveryId: FieldValue.delete(),
          });
        }
      }
    }

    transaction.set(deliveryRef, deliveryFor(details, partner));
    transaction.update(orderRef, {
      deliveryPartnerId: partner.id,
      deliveryId: deliveryRef.id,
      awaitingPartner: false,
    });
    transaction.update(chosen, {activeDeliveryId: deliveryRef.id});
    return previousPartner;
  });

  await notifyOffer(chosen, orderRef.id, deliveryRef.id);
  if (previous) {
    await notify(previous, {
      title: "Delivery reassigned",
      body: "An order you were given has gone to another partner.",
      data: {type: "deliveryCancelled", orderId: orderRef.id},
    });
    // The partner who lost it is free for another order.
    await offerWaitingOrders();
  }
  return deliveryRef.id;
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
