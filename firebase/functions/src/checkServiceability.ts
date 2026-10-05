import {HttpsError, onCall} from "firebase-functions/v2/https";

import {requireAuth} from "./lib/auth";
import {getActiveZones} from "./lib/firestore";
import {findServingZone, isValidCoordinate} from "./lib/geo";

/**
 * Returns { serviceable, zoneId, storeId } for a location, by comparing its
 * Haversine distance to every active zone's centre with that zone's radius.
 *
 * Request: { lat, lng }.
 */
export const checkServiceability = onCall(async (request) => {
  requireAuth(request);
  const {lat, lng} = (request.data ?? {}) as Record<string, unknown>;
  if (!isValidCoordinate(lat, lng)) {
    throw new HttpsError("invalid-argument", "Send a valid lat and lng.");
  }

  const match = findServingZone(
    await getActiveZones(),
    lat as number,
    lng as number,
  );
  return match
    ? {serviceable: true, zoneId: match.zone.id, storeId: match.zone.storeId}
    : {serviceable: false, zoneId: null, storeId: null};
});
