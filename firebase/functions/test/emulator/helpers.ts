// Shared setup for the emulator suites. These run under
// `firebase emulators:exec`, which sets the *_EMULATOR_HOST variables.

import {getApps, initializeApp as initializeAdminApp} from "firebase-admin/app";
import {getAuth as getAdminAuth} from "firebase-admin/auth";
import {getFirestore} from "firebase-admin/firestore";
import {deleteApp, initializeApp} from "firebase/app";
import {
  connectAuthEmulator,
  getAuth,
  signInWithCustomToken,
} from "firebase/auth";
import {
  connectFunctionsEmulator,
  getFunctions,
  httpsCallable,
} from "firebase/functions";

export const PROJECT_ID = process.env.GCLOUD_PROJECT ?? "demo-the-mart";

if (!process.env.FIRESTORE_EMULATOR_HOST) {
  throw new Error("Run these tests with `npm run test:emulator`.");
}

if (getApps().length === 0) initializeAdminApp({projectId: PROJECT_ID});

/** Admin SDK Firestore: bypasses security rules, for arranging test data. */
export const adminDb = getFirestore();

export async function clearFirestore(): Promise<void> {
  await fetch(
    `http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/` +
      `${PROJECT_ID}/databases/(default)/documents`,
    {method: "DELETE"},
  );
}

export interface Caller {
  call<T = unknown>(name: string, data?: unknown): Promise<T>;
  close(): Promise<void>;
}

let appCount = 0;

/**
 * A client that calls the functions the way an app would. With a uid it is
 * signed in as that user (plus any custom claims); without one it is
 * signed out.
 */
export async function callerFor(
  uid?: string,
  claims: Record<string, unknown> = {},
): Promise<Caller> {
  const app = initializeApp(
    {projectId: PROJECT_ID, apiKey: "fake-api-key"},
    `client-${appCount++}`,
  );
  if (uid) {
    const auth = getAuth(app);
    connectAuthEmulator(
      auth,
      `http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}`,
      {disableWarnings: true},
    );
    const token = await getAdminAuth().createCustomToken(uid, claims);
    await signInWithCustomToken(auth, token);
  }
  const functions = getFunctions(app, "asia-south1");
  connectFunctionsEmulator(functions, "127.0.0.1", 5001);
  return {
    call: async <T>(name: string, data?: unknown) =>
      (await httpsCallable(functions, name)(data)).data as T,
    close: () => deleteApp(app),
  };
}

/** Polls until `read` returns a value, for results written by a trigger. */
export async function waitFor<T>(
  read: () => Promise<T | null | undefined | false>,
  timeoutMs = 20_000,
): Promise<T> {
  const deadline = Date.now() + timeoutMs;
  for (;;) {
    const value = await read();
    if (value) return value;
    if (Date.now() > deadline) throw new Error("Timed out waiting for a trigger.");
    await new Promise((resolve) => setTimeout(resolve, 250));
  }
}

// ---- Fixtures: the worked example from the Requirements doc, section 9.2 ----

export const KM_PER_DEGREE_LAT = 111.19493;

export const STORE = {lat: 26.8549, lng: 75.8243};

/** A point `km` kilometres due north of the store. */
export const northOfStore = (km: number) => ({
  lat: STORE.lat + km / KM_PER_DEGREE_LAT,
  lng: STORE.lng,
});

export const PRICING = {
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

/** Retail: 230 less 15%. Wholesale: 200 less a fixed 20. */
export const RETAIL_PRICE = 195.5;
export const WHOLESALE_PRICE = 180;

export const USERS = {
  customer: "customer-1",
  approvedWholesaler: "wholesaler-approved",
  pendingWholesaler: "wholesaler-pending",
  admin: "admin-1",
  partner: "partner-1",
};

/** One zone, one product with both price blocks, fees, and the test users. */
export async function seedBackend(): Promise<void> {
  const batch = adminDb.batch();
  batch.set(adminDb.doc("zones/z1"), {
    name: "Malviya Nagar Zone",
    storeId: "store1",
    centerLat: STORE.lat,
    centerLng: STORE.lng,
    radiusKm: 3,
    active: true,
  });
  batch.set(adminDb.doc("settings/checkout"), {deliveryFee: 25, handlingFee: 5});
  batch.set(adminDb.doc("products/p1"), {
    name: "Whole Wheat Atta",
    description: "",
    images: ["https://example.com/atta.png"],
    category: "grocery",
    subCategory: "atta",
    packSize: "5 kg",
    stock: 40,
  });
  batch.set(adminDb.doc("products/p1/private/pricing"), PRICING);
  batch.set(adminDb.doc(`users/${USERS.customer}`), {
    phone: "+919000000001",
    name: "Asha",
    accountType: "customer",
    wholesaleApprovalStatus: null,
    fcmTokens: ["token-customer"],
  });
  batch.set(adminDb.doc(`users/${USERS.approvedWholesaler}`), {
    phone: "+919000000002",
    name: "Sharma Kirana",
    accountType: "wholesaler",
    wholesaleApprovalStatus: "approved",
    fcmTokens: ["token-wholesaler"],
  });
  batch.set(adminDb.doc(`users/${USERS.pendingWholesaler}`), {
    phone: "+919000000003",
    name: "Gupta Traders",
    accountType: "wholesaler",
    wholesaleApprovalStatus: "pending",
    fcmTokens: ["token-pending"],
  });
  await batch.commit();
}
