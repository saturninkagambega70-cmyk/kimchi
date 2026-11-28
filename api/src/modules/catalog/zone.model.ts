import { Schema, model, type InferSchemaType, type HydratedDocument } from "mongoose";

// Zones de livraison — ancre nommée + rayon (pas de GPS live).
const zoneSchema = new Schema(
  {
    id: { type: String, required: true, unique: true }, // ex: "ouaga-2000"
    name: { type: String, required: true },
    centerLat: { type: Number, required: true },
    centerLng: { type: Number, required: true },
    radiusKm: { type: Number, required: true, default: 5 },
    active: { type: Boolean, default: true },
  },
  { timestamps: true },
);

export type ZoneDoc = HydratedDocument<InferSchemaType<typeof zoneSchema>>;
export const Zone = model("Zone", zoneSchema);

export function zoneCovers(zone: { centerLat: number; centerLng: number; radiusKm: number }, lat: number, lng: number): boolean {
  const R = 6371;
  const dLat = ((lat - zone.centerLat) * Math.PI) / 180;
  const dLng = ((lng - zone.centerLng) * Math.PI) / 180;
  const a =
    Math.sin(dLat / 2) ** 2 +
    Math.cos((zone.centerLat * Math.PI) / 180) *
      Math.cos((lat * Math.PI) / 180) *
      Math.sin(dLng / 2) ** 2;
  const km = 2 * R * Math.asin(Math.sqrt(a));
  return km <= zone.radiusKm;
}
