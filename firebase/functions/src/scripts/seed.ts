// Seeds sample data for local development: one delivery zone, a few
// categories and products (with both price blocks), and checkout fees.
//
//   npm run seed            (with the emulators running)
//
// The data is made up. It only writes to the Firestore emulator, and refuses
// to run against a real project.

import {initializeApp} from "firebase-admin/app";
import {getFirestore} from "firebase-admin/firestore";

interface SeedProduct {
  id: string;
  name: string;
  description: string;
  category: string;
  subCategory: string;
  packSize: string;
  stock: number;
  pricing: Record<string, unknown>;
}

const categories = [
  {id: "grocery", name: "Grocery & Staples", parentId: null},
  {id: "atta", name: "Atta & Flours", parentId: "grocery"},
  {id: "dal", name: "Dals & Pulses", parentId: "grocery"},
  {id: "fresh", name: "Fresh Fruits & Vegetables", parentId: null},
  {id: "vegetables", name: "Fresh Vegetables", parentId: "fresh"},
];

const products: SeedProduct[] = [
  {
    id: "atta-5kg",
    name: "Whole Wheat Atta",
    description: "Stone-ground whole wheat flour.",
    category: "grocery",
    subCategory: "atta",
    packSize: "5 kg",
    stock: 120,
    pricing: {
      mrp: 250,
      customerPrice: 230,
      customerDiscountType: "percent",
      customerDiscountValue: 15,
      wholesaleMrp: 250,
      wholesalePrice: 200,
      wholesaleDiscountType: "fixed",
      wholesaleDiscountValue: 20,
      wholesaleMinQty: 12,
    },
  },
  {
    id: "toor-dal-1kg",
    name: "Toor Dal",
    description: "Unpolished toor dal.",
    category: "grocery",
    subCategory: "dal",
    packSize: "1 kg",
    stock: 80,
    pricing: {
      mrp: 180,
      customerPrice: 165,
      customerDiscountType: "fixed",
      customerDiscountValue: 10,
      wholesaleMrp: 180,
      wholesalePrice: 150,
      wholesaleDiscountType: "percent",
      wholesaleDiscountValue: 5,
      wholesaleMinQty: 10,
    },
  },
  {
    id: "tomato-1kg",
    name: "Tomato",
    description: "Fresh local tomatoes.",
    category: "fresh",
    subCategory: "vegetables",
    packSize: "1 kg",
    stock: 60,
    pricing: {
      mrp: 40,
      customerPrice: 36,
      customerDiscountType: "percent",
      customerDiscountValue: 0,
      wholesaleMrp: 40,
      wholesalePrice: 30,
      wholesaleDiscountType: "percent",
      wholesaleDiscountValue: 0,
      wholesaleMinQty: 20,
    },
  },
];

async function main(): Promise<void> {
  if (!process.env.FIRESTORE_EMULATOR_HOST) {
    throw new Error(
      "FIRESTORE_EMULATOR_HOST is not set. Start the emulators and run " +
        "`npm run seed`; this script never writes to a real project.",
    );
  }
  initializeApp({projectId: process.env.GCLOUD_PROJECT ?? "demo-the-mart"});
  const db = getFirestore();
  const batch = db.batch();

  batch.set(db.doc("zones/malviya-nagar"), {
    name: "Malviya Nagar Zone",
    storeId: "store-malviya-nagar",
    centerLat: 26.8549,
    centerLng: 75.8243,
    radiusKm: 3,
    active: true,
  });
  batch.set(db.doc("settings/checkout"), {deliveryFee: 25, handlingFee: 5});

  for (const {id, ...category} of categories) {
    batch.set(db.doc(`categories/${id}`), {...category, bannerImage: null});
  }
  for (const {id, pricing, ...product} of products) {
    batch.set(db.doc(`products/${id}`), {...product, images: []});
    batch.set(db.doc(`products/${id}/private/pricing`), pricing);
  }

  await batch.commit();
  console.log(
    `Seeded 1 zone, ${categories.length} categories, and ` +
      `${products.length} products into the emulator.`,
  );
}

main().catch((error) => {
  console.error(error instanceof Error ? error.message : error);
  process.exit(1);
});
