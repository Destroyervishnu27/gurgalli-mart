// Dual-pricing rules. This file is the only place a final price is computed;
// no client ever sees the inputs.

export type AccountType = "customer" | "wholesaler";
export type DiscountType = "percent" | "fixed";

/** The raw price blocks stored at products/{id}/private/pricing. */
export interface ProductPricing {
  mrp: number;
  customerPrice: number;
  customerDiscountType: DiscountType;
  customerDiscountValue: number;
  wholesaleMrp: number;
  wholesalePrice: number;
  wholesaleDiscountType: DiscountType;
  wholesaleDiscountValue: number;
  wholesaleMinQty: number | null;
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

/** Applies a percent or fixed discount to a base selling price. */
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
 * Picks the price block for the buyer's account type and returns the two
 * numbers the app shows. The final price is the base selling price minus the
 * discount, and is never above the MRP.
 */
export function resolvePrice(
  pricing: ProductPricing,
  accountType: AccountType,
): ResolvedPrice {
  if (accountType === "wholesaler") {
    const finalPrice = applyDiscount(
      pricing.wholesalePrice,
      pricing.wholesaleDiscountType,
      pricing.wholesaleDiscountValue,
    );
    const minQty = pricing.wholesaleMinQty;
    return {
      mrp: pricing.wholesaleMrp,
      finalPrice: Math.min(finalPrice, pricing.wholesaleMrp),
      minQty: minQty !== null && minQty > 1 ? minQty : null,
    };
  }
  const finalPrice = applyDiscount(
    pricing.customerPrice,
    pricing.customerDiscountType,
    pricing.customerDiscountValue,
  );
  return {
    mrp: pricing.mrp,
    finalPrice: Math.min(finalPrice, pricing.mrp),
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

function discountType(
  data: Record<string, unknown>,
  field: string,
): DiscountType {
  const value = data[field] ?? "percent";
  if (value !== "percent" && value !== "fixed") {
    throw new Error(`Pricing field "${field}" must be "percent" or "fixed".`);
  }
  return value;
}

/** Validates a pricing document read from Firestore. Throws if malformed. */
export function parsePricing(
  data: Record<string, unknown> | undefined,
): ProductPricing {
  if (!data) throw new Error("Pricing document is missing.");
  const minQty = data.wholesaleMinQty;
  return {
    mrp: amount(data, "mrp"),
    customerPrice: amount(data, "customerPrice"),
    customerDiscountType: discountType(data, "customerDiscountType"),
    customerDiscountValue: amount(data, "customerDiscountValue", 0),
    wholesaleMrp: amount(data, "wholesaleMrp"),
    wholesalePrice: amount(data, "wholesalePrice"),
    wholesaleDiscountType: discountType(data, "wholesaleDiscountType"),
    wholesaleDiscountValue: amount(data, "wholesaleDiscountValue", 0),
    wholesaleMinQty:
      typeof minQty === "number" && Number.isInteger(minQty) && minQty > 0
        ? minQty
        : null,
  };
}
