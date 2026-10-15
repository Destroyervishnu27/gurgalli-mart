// Gurgalli Mart's real stores and their starting delivery zones. This is the
// initial data only: once the Admin panel exists, zones are managed there.

export interface StoreZone {
  id: string;
  name: string;
  storeId: string;
  storeAddress: string;
  centerLat: number;
  centerLng: number;
  radiusKm: number;
  active: boolean;
}

export const storeZones: StoreZone[] = [
  {
    id: "mahesh-nagar",
    name: "Mahesh Nagar Zone",
    storeId: "store-mahesh-nagar",
    storeAddress:
      "92, 80 Feet Rd, Avadhpuri, Mahesh Nagar, Gopal Pura Mode, Jaipur, " +
      "Rajasthan 302015",
    centerLat: 26.8801016,
    centerLng: 75.785066,
    radiusKm: 5,
    active: true,
  },
];
