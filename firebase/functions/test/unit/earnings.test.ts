import {describe, expect, it} from "vitest";

import {
  DEFAULT_PAY_RATES,
  deliveryEarning,
  parsePayRates,
} from "../../src/lib/earnings";

describe("deliveryEarning", () => {
  const rates = {basePay: 25, perKmPay: 5};

  it("pays the base amount plus a rate per kilometre, in whole rupees", () => {
    expect(deliveryEarning(rates, 0)).toBe(25);
    expect(deliveryEarning(rates, 2)).toBe(35);
    expect(deliveryEarning(rates, 2.5)).toBe(38);
    expect(deliveryEarning(rates, 2.44)).toBe(37);
  });

  it("treats a missing or nonsense distance as zero", () => {
    expect(deliveryEarning(rates, -3)).toBe(25);
    expect(deliveryEarning(rates, Number.NaN)).toBe(25);
  });
});

describe("parsePayRates", () => {
  it("uses the defaults until an admin sets the rates", () => {
    expect(parsePayRates(undefined)).toEqual(DEFAULT_PAY_RATES);
    expect(parsePayRates({})).toEqual(DEFAULT_PAY_RATES);
  });

  it("reads the admin's rates and ignores unusable values", () => {
    expect(parsePayRates({basePay: 40, perKmPay: 0})).toEqual({
      basePay: 40,
      perKmPay: 0,
    });
    expect(parsePayRates({basePay: -1, perKmPay: "8"})).toEqual(
      DEFAULT_PAY_RATES,
    );
  });
});
