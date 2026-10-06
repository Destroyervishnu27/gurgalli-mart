// Creates the real store delivery zones from zones.ts in a Firebase project.
//
//   npm run seed-zones -- <project-id>
//
// A zone that already exists is left untouched, so this never overwrites a
// radius or status an admin has since changed. Against a real project it
// needs credentials: run `gcloud auth application-default login` first, or
// set GOOGLE_APPLICATION_CREDENTIALS to a service-account key (never commit
// it).

import {initializeApp} from "firebase-admin/app";
import {getFirestore} from "firebase-admin/firestore";

import {storeZones} from "./zones";

async function main(): Promise<void> {
  const projectId = process.argv[2];
  if (!projectId) {
    throw new Error("Usage: npm run seed-zones -- <project-id>");
  }
  initializeApp({projectId});
  const db = getFirestore();

  for (const {id, ...zone} of storeZones) {
    const ref = db.collection("zones").doc(id);
    if ((await ref.get()).exists) {
      console.log(`zones/${id} already exists on ${projectId}; left as is.`);
      continue;
    }
    await ref.set(zone);
    console.log(`Created zones/${id} (${zone.radiusKm} km) on ${projectId}.`);
  }
}

main().catch((error) => {
  console.error(error instanceof Error ? error.message : error);
  process.exit(1);
});
