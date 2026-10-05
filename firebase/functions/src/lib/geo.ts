// Radius-based serviceability. Runs only on the server so it cannot be
// bypassed from a client.

export interface Zone {
  id: string;
  name: string;
  storeId: string;
  centerLat: number;
  centerLng: number;
  radiusKm: number;
  active: boolean;
}

export interface ZoneMatch {
  zone: Zone;
  distanceKm: number;
}

const EARTH_RADIUS_KM = 6371;

const toRadians = (degrees: number): number => (degrees * Math.PI) / 180;

/** Great-circle distance between two GPS coordinates, in kilometres. */
export function haversineKm(
  lat1: number,
  lng1: number,
  lat2: number,
  lng2: number,
): number {
  const dLat = toRadians(lat2 - lat1);
  const dLng = toRadians(lng2 - lng1);
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(toRadians(lat1)) *
      Math.cos(toRadians(lat2)) *
      Math.sin(dLng / 2) ** 2;
  return 2 * EARTH_RADIUS_KM * Math.asin(Math.min(1, Math.sqrt(a)));
}

/**
 * The active zone that serves a location, or null if it is outside every
 * active zone. A location exactly on a zone's edge is inside it. When zones
 * overlap, the one with the nearest store wins.
 */
export function findServingZone(
  zones: Zone[],
  lat: number,
  lng: number,
): ZoneMatch | null {
  let best: ZoneMatch | null = null;
  for (const zone of zones) {
    if (!zone.active) continue;
    const distanceKm = haversineKm(lat, lng, zone.centerLat, zone.centerLng);
    if (distanceKm > zone.radiusKm) continue;
    if (best === null || distanceKm < best.distanceKm) {
      best = {zone, distanceKm};
    }
  }
  return best;
}

export function isValidCoordinate(lat: unknown, lng: unknown): boolean {
  return (
    typeof lat === "number" &&
    typeof lng === "number" &&
    Number.isFinite(lat) &&
    Number.isFinite(lng) &&
    Math.abs(lat) <= 90 &&
    Math.abs(lng) <= 180
  );
}

/** Reads a zones/{id} document into a Zone, or null if it is malformed. */
export function parseZone(
  id: string,
  data: Record<string, unknown>,
): Zone | null {
  const {centerLat, centerLng, radiusKm} = data;
  if (
    !isValidCoordinate(centerLat, centerLng) ||
    typeof radiusKm !== "number" ||
    !(radiusKm > 0)
  ) {
    return null;
  }
  return {
    id,
    name: typeof data.name === "string" ? data.name : "",
    storeId: typeof data.storeId === "string" ? data.storeId : "",
    centerLat: centerLat as number,
    centerLng: centerLng as number,
    radiusKm,
    active: data.active === true,
  };
}
