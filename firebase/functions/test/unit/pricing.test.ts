import {describe, expect, it} from "vitest";

import {
  applyDiscount,
  parsePricing,
  ProductPricing,
  resolvePrice,
  round2,
} from "../../src/lib/pricing";

const pricing: ProductPricing = {
  purchasePrice: 160,
  mrp: 250,
  discountType: "percent",
  discountValue: 15,
  wholesalePrice: 180,
  wholesaleMinQty: 12,
};

describe("applyDiscount", () => {
  it("takes a percentage off the price", () => {
    expect(applyDiscount(250, "percent", 15)).toBe(212.5);
    expect(applyDiscount(250, "percent", 0)).toBe(250);
  });

  it("takes a fixed amount off the price", () => {
    expect(applyDiscount(250, "fixed", 20)).toBe(230);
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
  it("charges a customer the MRP minus a percentage discount", () => {
    expect(resolvePrice(pricing, "customer")).toEqual({
      mrp: 250,
      finalPrice: 212.5,
      minQty: null,
    });
  });

  it("charges a customer the MRP minus a fixed discount", () => {
    const fixed = {...pricing, discountType: "fixed" as const, discountValue: 20};
    expect(resolvePrice(fixed, "customer").finalPrice).toBe(230);
  });

  it("charges a customer the full MRP when there is no discount", () => {
    expect(resolvePrice({...pricing, discountValue: 0}, "customer").finalPrice).toBe(250);
  });

  it("charges a wholesaler the wholesale price, with its minimum quantity", () => {
    expect(resolvePrice(pricing, "wholesaler")).toEqual({
      mrp: 250,
      finalPrice: 180,
      minQty: 12,
    });
  });

  it("does not apply the retail discount to the wholesale price", () => {
    const bigDiscount = {...pricing, discountValue: 90};
    expect(resolvePrice(bigDiscount, "wholesaler").finalPrice).toBe(180);
  });

  it("never returns the purchase price or any other raw field", () => {
    for (const accountType of ["customer", "wholesaler"] as const) {
      expect(Object.keys(resolvePrice(pricing, accountType)).sort()).toEqual([
        "finalPrice",
        "minQty",
        "mrp",
      ]);
    }
  });

  it("never charges a wholesaler more than the MRP", () => {
    const overpriced = {...pricing, wholesalePrice: 300};
    expect(resolvePrice(overpriced, "wholesaler").finalPrice).toBe(250);
  });

  it("treats a minimum quantity of 0 or 1 as no minimum", () => {
    expect(resolvePrice({...pricing, wholesaleMinQty: 0}, "wholesaler").minQty).toBeNull();
    expect(resolvePrice({...pricing, wholesaleMinQty: 1}, "wholesaler").minQty).toBeNull();
  });

  it("never gives a customer a minimum quantity", () => {
    expect(resolvePrice(pricing, "customer").minQty).toBeNull();
  });
});

describe("parsePricing", () => {
  it("accepts a complete pricing document", () => {
    expect(parsePricing({...pricing})).toEqual(pricing);
  });

  it("defaults to no discount, no minimum quantity, and no purchase price", () => {
    expect(parsePricing({mrp: 40, wholesalePrice: 30})).toEqual({
      purchasePrice: 0,
      mrp: 40,
      discountType: "percent",
      discountValue: 0,
      wholesalePrice: 30,
      wholesaleMinQty: 0,
    });
  });

  it("rejects a missing document, bad numbers, and unknown discount types", () => {
    expect(() => parsePricing(undefined)).toThrow();
    expect(() => parsePricing({...pricing, mrp: "250"})).toThrow();
    expect(() => parsePricing({...pricing, wholesalePrice: -1})).toThrow();
    expect(() => parsePricing({...pricing, wholesaleMinQty: 2.5})).toThrow();
    expect(() => parsePricing({...pricing, discountType: "bogo"})).toThrow();
    expect(() => parsePricing({mrp: 250})).toThrow();
  });
});
