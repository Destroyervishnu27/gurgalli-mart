// What a delivery partner is paid for one delivery.

export interface PayRates {
  /** Paid for every delivery, in rupees. */
  basePay: number;
  /** Added per kilometre from the store to the buyer, in rupees. */
  perKmPay: number;
}

/** Used until an admin sets `settings/delivery`. */
export const DEFAULT_PAY_RATES: PayRates = {basePay: 25, perKmPay: 5};

/** Reads `settings/delivery`, falling back to the defaults field by field. */
export function parsePayRates(data: Record<string, unknown> | undefined): PayRates {
  const rate = (value: unknown, fallback: number): number =>
    typeof value === "number" && Number.isFinite(value) && value >= 0
      ? value
      : fallback;
  return {
    basePay: rate(data?.basePay, DEFAULT_PAY_RATES.basePay),
    perKmPay: rate(data?.perKmPay, DEFAULT_PAY_RATES.perKmPay),
  };
}

/** The partner's pay for a delivery of `km` kilometres, in whole rupees. */
export function deliveryEarning(rates: PayRates, km: number): number {
  const distance = Number.isFinite(km) && km > 0 ? km : 0;
  return Math.round(rates.basePay + rates.perKmPay * distance);
}
