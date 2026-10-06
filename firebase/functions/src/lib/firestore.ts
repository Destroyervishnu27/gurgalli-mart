import {getApps, initializeApp} from "firebase-admin/app";
import {DocumentReference, getFirestore} from "firebase-admin/firestore";

import {AccountType} from "./pricing";
import {parseZone, Zone} from "./geo";

if (getApps().length === 0) initializeApp();

export const db = getFirestore();

export const userRef = (uid: string): DocumentReference =>
  db.collection("users").doc(uid);

export const productRef = (productId: string): DocumentReference =>
  db.collection("products").doc(productId);

/**
 * The raw pricing (purchase price, MRP, discount, wholesale price) lives in
 * a private sub-document that security rules hide from every non-admin
 * client. Functions read it with the Admin SDK.
 */
export const pricingRef = (productId: string): DocumentReference =>
  productRef(productId).collection("private").doc("pricing");

/** Document ids may not be empty or contain a slash. */
export const isDocId = (value: unknown): value is string =>
  typeof value === "string" && value.length > 0 && !value.includes("/");

export interface Buyer {
  accountType: AccountType;
  approvedWholesaler: boolean;
}

/** The signed-in user's buyer profile, or null if they have not signed up. */
export async function getBuyer(uid: string): Promise<Buyer | null> {
  const snapshot = await userRef(uid).get();
  if (!snapshot.exists) return null;
  const accountType: AccountType =
    snapshot.get("accountType") === "wholesaler" ? "wholesaler" : "customer";
  return {
    accountType,
    approvedWholesaler:
      accountType === "wholesaler" &&
      snapshot.get("wholesaleApprovalStatus") === "approved",
  };
}

export async function getActiveZones(): Promise<Zone[]> {
  const snapshot = await db
    .collection("zones")
    .where("active", "==", true)
    .get();
  const zones: Zone[] = [];
  for (const doc of snapshot.docs) {
    const zone = parseZone(doc.id, doc.data());
    if (zone) zones.push(zone);
  }
  return zones;
}
