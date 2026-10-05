import {describe, expect, it} from "vitest";

import {
  applyDiscount,
  parsePricing,
  ProductPricing,
  resolvePrice,
  round2,
} from "../../src/lib/pricing";

const pricing: ProductPricing = {
  mrp: 250,
  customerPrice: 230,
  customerDiscountType: "percent",
  customerDiscountValue: 15,
  wholesaleMrp: 250,
  wholesalePrice: 200,
  wholesaleDiscountType: "fixed",
  wholesaleDiscountValue: 20,
  wholesaleMinQty: 12,
};

describe("applyDiscount", () => {
  it("takes a percentage off the base price", () => {
    expect(applyDiscount(230, "percent", 15)).toBe(195.5);
    expect(applyDiscount(200, "percent", 0)).toBe(200);
  });

  it("takes a fixed amount off the base price", () => {
    expect(applyDiscount(200, "fixed", 20)).toBe(180);
  });

  it("rounds to the nearest paisa", () => {
    expect(applyDiscount(99.99, "percent", 33)).toBe(66.99);
    expect(round2(1.005)).toBe(1.01);
  });

  it("never goes below zero", () => {
    expect(applyDiscount(50, "fixed", 80)).toBe(0);
    expect(applyDiscount(50, "percent", 150)).toBe(0);
  });
});

describe("resolvePrice", () => {
  it("resolves the retail block for a customer, with no minimum quantity", () => {
    expect(resolvePrice(pricing, "customer")).toEqual({
      mrp: 250,
      finalPrice: 195.5,
      minQty: null,
    });
  });

  it("resolves the wholesale block for a wholesaler", () => {
    expect(resolvePrice(pricing, "wholesaler")).toEqual({
      mrp: 250,
      finalPrice: 180,
      minQty: 12,
    });
  });

  it("returns only mrp, finalPrice, and minQty", () => {
    expect(Object.keys(resolvePrice(pricing, "customer")).sort()).toEqual([
      "finalPrice",
      "minQty",
      "mrp",
    ]);
  });

  it("never returns a final price above the MRP", () => {
    const overpriced = {...pricing, customerPrice: 300, customerDiscountValue: 0};
    expect(resolvePrice(overpriced, "customer").finalPrice).toBe(250);
  });

  it("treats a minimum quantity of 1 or none as no minimum", () => {
    expect(
      resolvePrice({...pricing, wholesaleMinQty: 1}, "wholesaler").minQty,
    ).toBeNull();
    expect(
      resolvePrice({...pricing, wholesaleMinQty: null}, "wholesaler").minQty,
    ).toBeNull();
  });
});

describe("parsePricing", () => {
  it("accepts a complete pricing document", () => {
    expect(parsePricing({...pricing})).toEqual(pricing);
  });

  it("defaults missing discounts to none", () => {
    const parsed = parsePricing({
      mrp: 40,
      customerPrice: 36,
      wholesaleMrp: 40,
      wholesalePrice: 30,
    });
    expect(parsed.customerDiscountType).toBe("percent");
    expect(parsed.customerDiscountValue).toBe(0);
    expect(parsed.wholesaleMinQty).toBeNull();
  });

  it("rejects a missing document, bad numbers, and unknown discount types", () => {
    expect(() => parsePricing(undefined)).toThrow();
    expect(() => parsePricing({...pricing, mrp: "250"})).toThrow();
    expect(() => parsePricing({...pricing, wholesalePrice: -1})).toThrow();
    expect(() =>
      parsePricing({...pricing, customerDiscountType: "bogo"}),
    ).toThrow();
  });
});
