import * as logger from "firebase-functions/logger";
import {HttpsError, onCall} from "firebase-functions/v2/https";

import {requireAuth} from "./lib/auth";
import {db, getBuyer, isDocId, pricingRef} from "./lib/firestore";
import {parsePricing, ResolvedPrice, resolvePrice} from "./lib/pricing";

const MAX_PRODUCTS_PER_CALL = 50;

/**
 * Returns { mrp, finalPrice, minQty } for the caller's own account type.
 *
 * The caller sends only product ids: retail or wholesale pricing is chosen
 * from the account type stored on their user document, so an app cannot ask
 * for the other buyer type's price. An unapproved wholesaler gets no prices at all.
 *
 * Request: { productId } for one product, or { productIds: [...] } for a
 * listing. Response: the price, or { prices: { [productId]: price } } with
 * unknown products left out.
 */
export const resolveProductPrice = onCall(async (request) => {
  const uid = requireAuth(request);
  const data = (request.data ?? {}) as Record<string, unknown>;

  const single = data.productId !== undefined;
  const ids: unknown = single ? [data.productId] : data.productIds;
  if (
    !Array.isArray(ids) ||
    ids.length === 0 ||
    ids.length > MAX_PRODUCTS_PER_CALL ||
    !ids.every(isDocId)
  ) {
    throw new HttpsError(
      "invalid-argument",
      `Send a productId, or 1-${MAX_PRODUCTS_PER_CALL} productIds.`,
    );
  }

  const buyer = await getBuyer(uid);
  if (!buyer) {
    throw new HttpsError("failed-precondition", "Finish signing up first.");
  }
  if (buyer.accountType === "wholesaler" && !buyer.approvedWholesaler) {
    throw new HttpsError(
      "permission-denied",
      "Your wholesale account is awaiting approval.",
    );
  }

  const uniqueIds = [...new Set(ids as string[])];
  const snapshots = await db.getAll(...uniqueIds.map(pricingRef));
  const prices: Record<string, ResolvedPrice> = {};
  snapshots.forEach((snapshot, index) => {
    if (!snapshot.exists) return;
    try {
      prices[uniqueIds[index]] = resolvePrice(
        parsePricing(snapshot.data()),
        buyer.accountType,
      );
    } catch (error) {
      logger.error("Malformed pricing", {productId: uniqueIds[index], error});
    }
  });

  if (!single) return {prices};
  const price = prices[uniqueIds[0]];
  if (!price) throw new HttpsError("not-found", "Product not found.");
  return price;
});
