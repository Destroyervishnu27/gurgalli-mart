import {FieldValue} from "firebase-admin/firestore";
import {HttpsError, onCall} from "firebase-functions/v2/https";

import {requireAdmin} from "./lib/auth";
import {db, isDocId, userRef} from "./lib/firestore";
import {notify} from "./lib/notify";

/**
 * Admin-only. Approves (or rejects) a wholesaler after document review, and
 * records who decided and when so the decision is auditable.
 *
 * Request: { uid, decision?: "approved" | "rejected", reason?: string }.
 */
export const approveWholesaler = onCall(async (request) => {
  const adminUid = requireAdmin(request);
  const data = (request.data ?? {}) as Record<string, unknown>;
  const {uid} = data;
  const decision = data.decision ?? "approved";
  const reason = typeof data.reason === "string" ? data.reason : null;

  if (!isDocId(uid)) {
    throw new HttpsError("invalid-argument", "Send the wholesaler's uid.");
  }
  if (decision !== "approved" && decision !== "rejected") {
    throw new HttpsError(
      "invalid-argument",
      'decision must be "approved" or "rejected".',
    );
  }

  const ref = userRef(uid);
  await db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(ref);
    if (!snapshot.exists) {
      throw new HttpsError("not-found", "User not found.");
    }
    if (snapshot.get("accountType") !== "wholesaler") {
      throw new HttpsError(
        "failed-precondition",
        "This user is not a wholesaler.",
      );
    }
    transaction.update(ref, {
      wholesaleApprovalStatus: decision,
      wholesaleReview: {
        by: adminUid,
        at: FieldValue.serverTimestamp(),
        reason,
      },
    });
  });

  await notify(
    ref,
    decision === "approved"
      ? {
          title: "Your wholesale account is approved",
          body: "You can now see wholesale prices and place orders.",
          data: {type: "wholesaleApproval", status: decision},
        }
      : {
          title: "Your wholesale account was not approved",
          body: reason ?? "Please contact support for details.",
          data: {type: "wholesaleApproval", status: decision},
        },
  );

  return {uid, wholesaleApprovalStatus: decision};
});
