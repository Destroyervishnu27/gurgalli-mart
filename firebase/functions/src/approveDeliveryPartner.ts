import {FieldValue} from "firebase-admin/firestore";
import {HttpsError, onCall} from "firebase-functions/v2/https";

import {requireAdmin} from "./lib/auth";
import {offerWaitingOrders, partnerRef} from "./lib/delivery";
import {db, isDocId} from "./lib/firestore";
import {notify} from "./lib/notify";

/**
 * Admin-only. Approves (or rejects) a delivery partner after reviewing
 * their KYC documents, and records who decided and when.
 *
 * Request: { partnerId, decision?: "approved" | "rejected", reason? }.
 * A reason is needed to reject, and is shown to the partner. Rejecting a
 * partner who was approved takes them off duty.
 */
export const approveDeliveryPartner = onCall(async (request) => {
  const adminUid = requireAdmin(request);
  const data = (request.data ?? {}) as Record<string, unknown>;
  const {partnerId} = data;
  const decision = data.decision ?? "approved";
  const reason = typeof data.reason === "string" ? data.reason.trim() : "";

  if (!isDocId(partnerId)) {
    throw new HttpsError("invalid-argument", "Send the partnerId.");
  }
  if (decision !== "approved" && decision !== "rejected") {
    throw new HttpsError(
      "invalid-argument",
      'decision must be "approved" or "rejected".',
    );
  }
  if (decision === "rejected" && reason === "") {
    throw new HttpsError(
      "invalid-argument",
      "Give the partner a reason for the rejection.",
    );
  }

  const ref = partnerRef(partnerId);
  await db.runTransaction(async (transaction) => {
    const partner = await transaction.get(ref);
    if (!partner.exists) {
      throw new HttpsError("not-found", "Delivery partner not found.");
    }
    if (decision === "rejected" && partner.get("activeDeliveryId")) {
      throw new HttpsError(
        "failed-precondition",
        "This partner is holding an order. Reassign or cancel it first.",
      );
    }
    transaction.update(ref, {
      kycStatus: decision,
      rejectionReason: decision === "rejected" ? reason : FieldValue.delete(),
      kycReview: {by: adminUid, at: FieldValue.serverTimestamp()},
      ...(decision === "rejected" ? {isOnline: false} : {}),
    });
  });

  await notify(
    ref,
    decision === "approved"
      ? {
          title: "You are approved",
          body: "Go on duty in the app to start receiving orders.",
          data: {type: "kycReview", status: decision},
        }
      : {
          title: "Your documents were not approved",
          body: reason,
          data: {type: "kycReview", status: decision},
        },
  );
  // Nothing to offer a partner who is off duty, but harmless to check.
  if (decision === "approved") await offerWaitingOrders();

  return {partnerId, kycStatus: decision};
});
