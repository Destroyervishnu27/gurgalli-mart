import {describe, expect, it} from "vitest";

import {
  findServingZone,
  haversineKm,
  isValidCoordinate,
  parseZone,
  Zone,
} from "../../src/lib/geo";

const KM_PER_DEGREE_LAT = 111.19493;

const zone: Zone = {
  id: "z1",
  name: "Malviya Nagar Zone",
  storeId: "store1",
  centerLat: 26.8549,
  centerLng: 75.8243,
  radiusKm: 3,
  active: true,
};

/** A point `km` kilometres due north of the zone centre. */
const north = (km: number) => ({
  lat: zone.centerLat + km / KM_PER_DEGREE_LAT,
  lng: zone.centerLng,
});

describe("haversineKm", () => {
  it("is zero for the same point", () => {
    expect(haversineKm(26.85, 75.82, 26.85, 75.82)).toBe(0);
  });

  it("matches a known distance (Jaipur to Delhi, about 236 km)", () => {
    const km = haversineKm(26.9124, 75.7873, 28.6139, 77.209);
    expect(km).toBeGreaterThan(230);
    expect(km).toBeLessThan(242);
  });

  it("is symmetric", () => {
    expect(haversineKm(26.9, 75.8, 28.6, 77.2)).toBeCloseTo(
      haversineKm(28.6, 77.2, 26.9, 75.8),
      9,
    );
  });
});

describe("findServingZone", () => {
  it("serves an address at the store", () => {
    const match = findServingZone([zone], zone.centerLat, zone.centerLng);
    expect(match?.zone.id).toBe("z1");
    expect(match?.distanceKm).toBe(0);
  });

  it("serves an address just inside the radius", () => {
    const {lat, lng} = north(2.99);
    expect(findServingZone([zone], lat, lng)?.zone.id).toBe("z1");
  });

  it("does not serve an address just outside the radius", () => {
    const {lat, lng} = north(3.01);
    expect(findServingZone([zone], lat, lng)).toBeNull();
  });

  it("serves an address exactly on the edge", () => {
    const {lat, lng} = north(2);
    const exact = haversineKm(lat, lng, zone.centerLat, zone.centerLng);
    const edgeZone = {...zone, radiusKm: exact};
    expect(findServingZone([edgeZone], lat, lng)?.zone.id).toBe("z1");
  });

  it("ignores inactive zones", () => {
    const inactive = {...zone, active: false};
    expect(findServingZone([inactive], zone.centerLat, zone.centerLng)).toBeNull();
  });

  it("picks the nearest store when zones overlap", () => {
    const farther: Zone = {
      ...zone,
      id: "z2",
      storeId: "store2",
      centerLat: north(2).lat,
      radiusKm: 5,
    };
    const {lat, lng} = north(0.5);
    expect(findServingZone([farther, zone], lat, lng)?.zone.storeId).toBe(
      "store1",
    );
    const nearSecond = north(1.8);
    expect(
      findServingZone([zone, farther], nearSecond.lat, nearSecond.lng)?.zone
        .storeId,
    ).toBe("store2");
  });

  it("returns null when there are no zones", () => {
    expect(findServingZone([], 26.85, 75.82)).toBeNull();
  });
});

describe("isValidCoordinate", () => {
  it("accepts real coordinates and rejects everything else", () => {
    expect(isValidCoordinate(26.85, 75.82)).toBe(true);
    expect(isValidCoordinate(-90, 180)).toBe(true);
    expect(isValidCoordinate(91, 0)).toBe(false);
    expect(isValidCoordinate(0, 181)).toBe(false);
    expect(isValidCoordinate("26.85", 75.82)).toBe(false);
    expect(isValidCoordinate(NaN, 75.82)).toBe(false);
    expect(isValidCoordinate(undefined, undefined)).toBe(false);
  });
});

describe("parseZone", () => {
  it("reads a well-formed zone document", () => {
    const {id, ...data} = zone;
    expect(parseZone(id, data)).toEqual(zone);
  });

  it("treats a zone without active: true as inactive", () => {
    expect(
      parseZone("z", {centerLat: 26, centerLng: 75, radiusKm: 3})?.active,
    ).toBe(false);
  });

  it("rejects a zone with bad coordinates or a non-positive radius", () => {
    expect(parseZone("z", {centerLat: 200, centerLng: 75, radiusKm: 3})).toBeNull();
    expect(parseZone("z", {centerLat: 26, centerLng: 75, radiusKm: 0})).toBeNull();
    expect(parseZone("z", {centerLat: 26, centerLng: 75})).toBeNull();
  });
});
