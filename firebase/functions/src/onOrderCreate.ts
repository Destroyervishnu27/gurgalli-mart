import {randomInt} from "node:crypto";

import {
  DocumentData,
  DocumentReference,
  FieldValue,
  Timestamp,
} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import {onDocumentCreated} from "firebase-functions/v2/firestore";

import {offerOrder} from "./lib/delivery";
import {
  db,
  getActiveZones,
  getBuyer,
  isDocId,
  pricingRef,
  productRef,
} from "./lib/firestore";
import {findServingZone, isValidCoordinate, Zone} from "./lib/geo";
import {parsePricing, resolvePrice, round2} from "./lib/pricing";

const MAX_ORDER_LINES = 50;

/** How far ahead a delivery or pickup slot may be booked. */
const MAX_SLOT_DAYS_AHEAD = 3;

/** A reason the order cannot be accepted; it is cancelled with this code. */
class OrderRejection extends Error {
  constructor(
    readonly code: string,
    message: string,
  ) {
    super(message);
  }
}

interface OrderLine {
  productId: string;
  qty: number;
}

/** Reads the client's items, merging repeated products into one line. */
function parseLines(items: unknown): OrderLine[] {
  if (!Array.isArray(items) || items.length === 0) {
    throw new OrderRejection("empty-order", "The order has no items.");
  }
  const quantities = new Map<string, number>();
  for (const item of items as Array<Record<string, unknown> | null>) {
    const productId = item?.productId;
    const qty = item?.qty;
    if (
      !isDocId(productId) ||
      typeof qty !== "number" ||
      !Number.isInteger(qty) ||
      qty < 1
    ) {
      throw new OrderRejection("invalid-items", "The order items are invalid.");
    }
    quantities.set(productId, (quantities.get(productId) ?? 0) + qty);
  }
  if (quantities.size > MAX_ORDER_LINES) {
    throw new OrderRejection("too-many-items", "The order has too many items.");
  }
  return [...quantities].map(([productId, qty]) => ({productId, qty}));
}

/**
 * Checks an optional delivery/pickup slot. No slot means "as soon as
 * possible". A slot must be a real window that has not already ended and is
 * not too far ahead.
 */
function checkSlot(slot: unknown): void {
  if (slot === undefined || slot === null) return;
  const {start, end} = slot as {start?: unknown; end?: unknown};
  const now = Date.now();
  const latestStart = now + MAX_SLOT_DAYS_AHEAD * 24 * 60 * 60 * 1000;
  if (
    !(start instanceof Timestamp) ||
    !(end instanceof Timestamp) ||
    start.toMillis() >= end.toMillis() ||
    end.toMillis() <= now ||
    start.toMillis() > latestStart
  ) {
    throw new OrderRejection(
      "invalid-slot",
      "That time slot is no longer available. Please choose another.",
    );
  }
}

/** The coupon document for a code the buyer entered, if they entered one. */
async function findCoupon(code: unknown): Promise<DocumentReference | null> {
  if (code === undefined || code === null) return null;
  const normalised = typeof code === "string" ? code.trim().toUpperCase() : "";
  const match =
    normalised === ""
      ? null
      : await db
          .collection("coupons")
          .where("code", "==", normalised)
          .limit(1)
          .get();
  if (!match || match.empty) {
    throw new OrderRejection("coupon-invalid", "That coupon code is not valid.");
  }
  return match.docs[0].ref;
}

/**
 * Checks a coupon against the order and returns the discount it gives.
 * Throws an OrderRejection saying why if it cannot be used.
 */
function couponDiscount(coupon: DocumentData, itemTotal: number): number {
  const now = Date.now();
  const from: unknown = coupon.validFrom;
  const to: unknown = coupon.validTo;
  if (coupon.active === false) {
    throw new OrderRejection("coupon-invalid", "That coupon is not available.");
  }
  if (from instanceof Timestamp && from.toMillis() > now) {
    throw new OrderRejection("coupon-invalid", "That coupon is not active yet.");
  }
  if (to instanceof Timestamp && to.toMillis() < now) {
    throw new OrderRejection("coupon-invalid", "That coupon has expired.");
  }
  const limit: unknown = coupon.usageLimit;
  const used = typeof coupon.usedCount === "number" ? coupon.usedCount : 0;
  if (typeof limit === "number" && used >= limit) {
    throw new OrderRejection(
      "coupon-invalid",
      "That coupon has been fully used.",
    );
  }
  const minimum =
    typeof coupon.minOrderValue === "number" ? coupon.minOrderValue : 0;
  if (itemTotal < minimum) {
    throw new OrderRejection(
      "coupon-invalid",
      `That coupon needs items worth at least ₹${minimum}.`,
    );
  }
  const value = typeof coupon.value === "number" && coupon.value > 0 ? coupon.value : 0;
  const discount = coupon.type === "percent" ? (itemTotal * value) / 100 : value;
  return round2(Math.min(discount, itemTotal));
}

async function getCheckoutFees(): Promise<{
  deliveryFee: number;
  handlingFee: number;
}> {
  const settings = await db.collection("settings").doc("checkout").get();
  const fee = (field: string): number => {
    const value: unknown = settings.get(field);
    return typeof value === "number" && value > 0 ? round2(value) : 0;
  };
  return {deliveryFee: fee("deliveryFee"), handlingFee: fee("handlingFee")};
}

/**
 * Validates and prices the order on the server, reserves stock, records the
 * payment, empties the buyer's cart, and marks the order confirmed. Returns
 * whether it is a home delivery, which needs a delivery partner.
 */
async function confirmOrder(
  orderRef: DocumentReference,
  order: DocumentData,
): Promise<boolean> {
  const userId: unknown = order.userId;
  const buyer = isDocId(userId) ? await getBuyer(userId) : null;
  if (!isDocId(userId) || !buyer) {
    throw new OrderRejection("user-not-found", "No account for this order.");
  }
  if (buyer.accountType === "wholesaler" && !buyer.approvedWholesaler) {
    throw new OrderRejection(
      "wholesaler-not-approved",
      "Your wholesale account is awaiting approval.",
    );
  }

  // Version 1 takes Cash on Delivery only.
  if (order.paymentMethod !== undefined && order.paymentMethod !== "cod") {
    throw new OrderRejection(
      "payment-method-unavailable",
      "Only Cash on Delivery is available right now.",
    );
  }

  const lines = parseLines(order.items);
  checkSlot(order.slot);

  const homeDelivery = order.fulfilmentType !== "pickupPoint";
  const zones = await getActiveZones();
  let zone: Zone;
  if (homeDelivery) {
    const lat: unknown = order.address?.lat;
    const lng: unknown = order.address?.lng;
    const match = isValidCoordinate(lat, lng)
      ? findServingZone(zones, lat as number, lng as number)
      : null;
    if (!match) {
      throw new OrderRejection(
        "not-serviceable",
        "We don't deliver to this address yet.",
      );
    }
    zone = match.zone;
  } else {
    // The buyer collects from the store behind the zone they picked. It only
    // has to be a real, active zone; they can travel to any store.
    const pickup = zones.find((candidate) => candidate.id === order.pickupZoneId);
    if (!pickup) {
      throw new OrderRejection(
        "pickup-unavailable",
        "That pickup point is not available. Please choose another.",
      );
    }
    zone = pickup;
  }

  const fees = await getCheckoutFees();
  const couponRef = await findCoupon(order.couponCode);

  await db.runTransaction(async (transaction) => {
    const current = await transaction.get(orderRef);
    if (current.get("status") !== "placed") return; // Already processed.

    const products = await transaction.getAll(
      ...lines.map((line) => productRef(line.productId)),
    );
    const pricings = await transaction.getAll(
      ...lines.map((line) => pricingRef(line.productId)),
    );
    const coupon = couponRef ? await transaction.get(couponRef) : null;

    let itemTotal = 0;
    const items = lines.map((line, index) => {
      const product = products[index];
      const pricing = pricings[index];
      if (!product.exists || !pricing.exists) {
        throw new OrderRejection(
          "product-unavailable",
          "An item in your order is no longer available.",
        );
      }
      const name = String(product.get("name") ?? "");
      const price = resolvePrice(
        parsePricing(pricing.data()),
        buyer.accountType,
      );
      if (price.minQty !== null && line.qty < price.minQty) {
        throw new OrderRejection(
          "below-min-qty",
          `${name} has a minimum order quantity of ${price.minQty}.`,
        );
      }
      const stock: unknown = product.get("stock");
      if (typeof stock !== "number" || stock < line.qty) {
        throw new OrderRejection("out-of-stock", `${name} is out of stock.`);
      }
      itemTotal += price.finalPrice * line.qty;

      const images: unknown = product.get("images");
      return {
        productId: line.productId,
        name,
        image: Array.isArray(images) && images.length > 0 ? images[0] : null,
        qty: line.qty,
        mrp: price.mrp,
        unitPrice: price.finalPrice,
      };
    });

    lines.forEach((line) => {
      transaction.update(productRef(line.productId), {
        stock: FieldValue.increment(-line.qty),
      });
    });

    itemTotal = round2(itemTotal);
    const deliveryFee = homeDelivery ? fees.deliveryFee : 0;
    // The coupon is checked against the server's item total, and counted
    // as used in the same transaction that accepts the order.
    const discount = coupon ? couponDiscount(coupon.data() ?? {}, itemTotal) : 0;
    if (couponRef) {
      transaction.update(couponRef, {usedCount: FieldValue.increment(1)});
    }
    const grandTotal = round2(
      itemTotal - discount + deliveryFee + fees.handlingFee,
    );

    // Cash is collected at the door or the counter, so the payment starts
    // out pending.
    const paymentRef = db.collection("payments").doc();
    transaction.set(paymentRef, {
      orderId: orderRef.id,
      userId,
      provider: "cod",
      method: "cod",
      status: "pending",
      amount: grandTotal,
      createdAt: FieldValue.serverTimestamp(),
    });

    transaction.update(orderRef, {
      items,
      accountTypeAtOrder: buyer.accountType,
      status: "confirmed",
      confirmedAt: FieldValue.serverTimestamp(),
      zoneId: zone.id,
      storeId: zone.storeId,
      paymentMethod: "cod",
      paymentId: paymentRef.id,
      // A home delivery waits here until a partner is offered it.
      awaitingPartner: homeDelivery,
      couponCode: coupon ? String(coupon.get("code")) : null,
      totals: {
        itemTotal,
        deliveryFee,
        handlingFee: fees.handlingFee,
        taxes: 0,
        discount,
        grandTotal,
      },
    });

    // The handover code lives where only the buyer can read it, so they
    // have to give it to the delivery partner or the pickup counter.
    transaction.set(orderRef.collection("private").doc("delivery"), {
      otp: String(randomInt(0, 10000)).padStart(4, "0"),
    });

    // The cart has become this order.
    transaction.set(db.collection("carts").doc(userId), {
      items: [],
      updatedAt: FieldValue.serverTimestamp(),
    });
  });

  return homeDelivery;
}

/**
 * Runs when a buyer app creates orders/{orderId} with status "placed".
 *
 * The client supplies only product ids, quantities, how it wants the order
 * (home delivery to an address, or pickup), and an optional time slot. This
 * function checks serviceability, resolves every price for the buyer's
 * account type, enforces minimum quantities, reserves stock, writes the
 * totals (less any valid coupon) and a Cash on Delivery payment record,
 * empties the cart, and then
 * offers a home delivery to the nearest free partner. If nobody is on duty
 * the order waits and is offered as soon as a partner becomes free. An
 * order that fails any check is cancelled with a reason.
 */
export const onOrderCreate = onDocumentCreated(
  "orders/{orderId}",
  async (event) => {
    const snapshot = event.data;
    if (!snapshot) return;
    const order = snapshot.data();
    if (order.status !== "placed") return;

    let homeDelivery: boolean;
    try {
      homeDelivery = await confirmOrder(snapshot.ref, order);
    } catch (error) {
      if (!(error instanceof OrderRejection)) throw error;
      logger.info("Order rejected", {order: snapshot.id, code: error.code});
      const rejection = error;
      // In a transaction so that an order deleted in the meantime is left
      // alone rather than failing the function.
      await db.runTransaction(async (transaction) => {
        const current = await transaction.get(snapshot.ref);
        if (!current.exists) return;
        transaction.update(snapshot.ref, {
          status: "cancelled",
          cancelReason: rejection.code,
          cancelMessage: rejection.message,
        });
      });
      return;
    }

    if (homeDelivery) await offerOrder(snapshot.ref);
  },
);
