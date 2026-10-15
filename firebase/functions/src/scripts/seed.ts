// Seeds data for local development: the real store zones from zones.ts,
// plus the sample catalogue from sampleCatalogue.ts.
//
//   npm run seed            (with the emulators running)
//
// The catalogue and fees are made up. It only writes to the Firestore
// emulator, and refuses to run against a real project.

import {initializeApp} from "firebase-admin/app";
import {getFirestore} from "firebase-admin/firestore";

import {
  sampleBanners,
  sampleCategories,
  sampleCheckoutSettings,
  sampleCoupons,
  sampleProducts,
  sampleSearchSettings,
} from "./sampleCatalogue";
import {storeZones} from "./zones";

async function main(): Promise<void> {
  if (!process.env.FIRESTORE_EMULATOR_HOST) {
    throw new Error(
      "FIRESTORE_EMULATOR_HOST is not set. Start the emulators and run " +
        "`npm run seed`; this script never writes to a real project.",
    );
  }
  initializeApp({projectId: process.env.GCLOUD_PROJECT ?? "demo-gurgalli-mart"});
  const db = getFirestore();
  const batch = db.batch();

  for (const {id, ...zone} of storeZones) {
    batch.set(db.doc(`zones/${id}`), zone);
  }
  batch.set(db.doc("settings/checkout"), sampleCheckoutSettings);
  for (const {id, ...category} of sampleCategories) {
    batch.set(db.doc(`categories/${id}`), {
      ...category,
      bannerImage: null,
      sample: true,
    });
  }
  for (const {id, product, pricing} of sampleProducts) {
    batch.set(db.doc(`products/${id}`), product);
    batch.set(db.doc(`products/${id}/private/pricing`), pricing);
  }
  for (const {id, ...banner} of sampleBanners) {
    batch.set(db.doc(`banners/${id}`), banner);
  }
  for (const {id, ...coupon} of sampleCoupons) {
    batch.set(db.doc(`coupons/${id}`), coupon);
  }
  batch.set(db.doc("settings/search"), sampleSearchSettings);

  await batch.commit();
  console.log(
    `Seeded ${storeZones.length} zone(s), ${sampleCategories.length} ` +
      `categories, ${sampleProducts.length} products, and ` +
      `${sampleBanners.length} banners into the emulator.`,
  );
}

main().catch((error) => {
  console.error(error instanceof Error ? error.message : error);
  process.exit(1);
});
