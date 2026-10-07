import {onDocumentWritten} from "firebase-functions/v2/firestore";

import {db} from "./lib/firestore";
import {buildKeywords} from "./lib/search";

/**
 * Keeps a product's `keywords` in step with its name, so it can be found by
 * search. Running on the server means the Admin apps never have to build
 * keywords themselves, and there is one definition of how search matches.
 */
export const onProductWrite = onDocumentWritten(
  "products/{productId}",
  async (event) => {
    const product = event.data?.after;
    if (!product?.exists) return;

    const wanted = buildKeywords(String(product.get("name") ?? ""));
    const current: unknown = product.get("keywords");
    const unchanged =
      Array.isArray(current) &&
      current.length === wanted.length &&
      current.every((keyword, index) => keyword === wanted[index]);
    if (unchanged) return;
    // This write triggers the function again; that run finds nothing to do.
    // A product deleted since the event is left alone.
    await db.runTransaction(async (transaction) => {
      if (!(await transaction.get(product.ref)).exists) return;
      transaction.update(product.ref, {keywords: wanted});
    });
  },
);
