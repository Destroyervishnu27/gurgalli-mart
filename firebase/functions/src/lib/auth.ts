import {CallableRequest, HttpsError} from "firebase-functions/v2/https";

/** Returns the caller's uid, or rejects an unauthenticated call. */
export function requireAuth(request: CallableRequest): string {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Sign in to continue.");
  }
  return request.auth.uid;
}

/** Returns the caller's uid, or rejects a caller without the admin claim. */
export function requireAdmin(request: CallableRequest): string {
  const uid = requireAuth(request);
  if (request.auth?.token.admin !== true) {
    throw new HttpsError("permission-denied", "Admins only.");
  }
  return uid;
}
