import {setGlobalOptions} from "firebase-functions/v2";

// Mumbai, to match the Firestore/Storage location. Cap instances so a runaway
// function cannot run up a bill during development.
setGlobalOptions({region: "asia-south1", maxInstances: 10});

// Cloud Functions are added in Phase 2 (resolveProductPrice,
// checkServiceability, onOrderCreate, onOrderStatusUpdate, approveWholesaler,
// processRefund).
