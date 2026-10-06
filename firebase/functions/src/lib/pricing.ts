// Pricing rules. This file is the only place a final price is computed; no
// client ever sees the inputs.
//
// The admin enters, per product: the purchase price (the business's own
// cost, never shown to a buyer), the MRP, a discount (percent or fixed), a
// wholesale price, and an optional wholesale minimum order quantity.
//
//   Retail customer pays:  MRP minus the discount
//   Wholesaler pays:       the wholesale price

export type AccountType = "customer" | "wholesaler";
export type DiscountType = "percent" | "fixed";

/** The raw pricing stored at products/{id}/private/pricing. */
export interface ProductPricing {
  purchasePrice: number;
  mrp: number;
  discountType: DiscountType;
  discountValue: number;
  wholesalePrice: number;
  /** 0 means no minimum. */
  wholesaleMinQty: number;
}

/** What a buyer app is allowed to see. */
export interface ResolvedPrice {
  mrp: number;
  finalPrice: number;
  minQty: number | null;
}

export function round2(amount: number): number {
  return Math.round((amount + Number.EPSILON) * 100) / 100;
}

/** Takes a percent or fixed discount off a price, never going below zero. */
export function applyDiscount(
  price: number,
  type: DiscountType,
  value: number,
): number {
  const discounted =
    type === "fixed" ? price - value : price * (1 - value / 100);
  return round2(Math.max(0, discounted));
}

/**
 * Returns the two numbers the buyer's app shows, for their account type.
 * Neither buyer type is ever charged more than the MRP.
 */
export function resolvePrice(
  pricing: ProductPricing,
  accountType: AccountType,
): ResolvedPrice {
  if (accountType === "wholesaler") {
    return {
      mrp: pricing.mrp,
      finalPrice: round2(Math.min(pricing.wholesalePrice, pricing.mrp)),
      minQty: pricing.wholesaleMinQty > 1 ? pricing.wholesaleMinQty : null,
    };
  }
  return {
    mrp: pricing.mrp,
    finalPrice: applyDiscount(
      pricing.mrp,
      pricing.discountType,
      pricing.discountValue,
    ),
    minQty: null,
  };
}

function amount(
  data: Record<string, unknown>,
  field: string,
  fallback?: number,
): number {
  const value = data[field] ?? fallback;
  if (typeof value !== "number" || !Number.isFinite(value) || value < 0) {
    throw new Error(`Pricing field "${field}" must be a non-negative number.`);
  }
  return value;
}

/** Validates a pricing document read from Firestore. Throws if malformed. */
export function parsePricing(
  data: Record<string, unknown> | undefined,
): ProductPricing {
  if (!data) throw new Error("Pricing document is missing.");
  const discountType = data.discountType ?? "percent";
  if (discountType !== "percent" && discountType !== "fixed") {
    throw new Error('Pricing field "discountType" must be "percent" or "fixed".');
  }
  const minQty = amount(data, "wholesaleMinQty", 0);
  if (!Number.isInteger(minQty)) {
    throw new Error('Pricing field "wholesaleMinQty" must be a whole number.');
  }
  return {
    purchasePrice: amount(data, "purchasePrice", 0),
    mrp: amount(data, "mrp"),
    discountType,
    discountValue: amount(data, "discountValue", 0),
    wholesalePrice: amount(data, "wholesalePrice"),
    wholesaleMinQty: minQty,
  };
}
