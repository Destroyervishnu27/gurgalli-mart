import {setGlobalOptions} from "firebase-functions/v2";

// Imported first by index.ts so these apply to every function.
// Mumbai, to match the Firestore/Storage location. Instances are capped so a
// runaway function cannot run up a bill.
setGlobalOptions({region: "asia-south1", maxInstances: 10});
