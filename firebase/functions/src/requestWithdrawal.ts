import {FieldValue} from "firebase-admin/firestore";
import {HttpsError, onCall} from "firebase-functions/v2/https";

import {requireAuth} from "./lib/auth";
import {partnerRef} from "./lib/delivery";
import {db} from "./lib/firestore";

/**
 * A delivery partner asks for some of their earnings to be paid out.
 *
 * Request: { amount } in whole rupees. The amount leaves the partner's
 * balance at once and a `withdrawals` document records the request, with
 * the bank details to pay it to. Nothing is transferred here: an admin pays
 * it and marks it paid.
 */
export const requestWithdrawal = onCall(async (request) => {
  const uid = requireAuth(request);
  const amount: unknown = (request.data as Record<string, unknown> | null)?.amount;
  if (typeof amount !== "number" || !Number.isInteger(amount) || amount < 1) {
    throw new HttpsError("invalid-argument", "Enter an amount in whole rupees.");
  }

  const self = partnerRef(uid);
  const withdrawalRef = db.collection("withdrawals").doc();
  const balance = await db.runTransaction(async (transaction) => {
    const partner = await transaction.get(self);
    if (!partner.exists) {
      throw new HttpsError("not-found", "Register as a delivery partner first.");
    }
    const current: unknown = partner.get("balance");
    const available = typeof current === "number" ? current : 0;
    if (amount > available) {
      throw new HttpsError(
        "failed-precondition",
        "That is more than your available balance.",
      );
    }
    const bank: unknown = partner.get("bank");
    if (typeof bank !== "object" || bank === null) {
      throw new HttpsError(
        "failed-precondition",
        "Add your bank details before withdrawing.",
      );
    }
    transaction.set(withdrawalRef, {
      partnerId: uid,
      partnerName: partner.get("name") ?? "",
      amount,
      status: "requested",
      bank,
      createdAt: FieldValue.serverTimestamp(),
    });
    transaction.update(self, {balance: FieldValue.increment(-amount)});
    return available - amount;
  });

  return {withdrawalId: withdrawalRef.id, balance};
});
