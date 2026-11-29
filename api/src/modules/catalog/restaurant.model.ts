import { Schema, model, type InferSchemaType, type HydratedDocument } from "mongoose";

const restaurantSchema = new Schema(
  {
    name: { type: String, required: true, trim: true, index: "text" },
    zoneId: { type: String, required: true, index: true }, // ref logique vers zones.id
    address: { type: String, required: true },
    phone: { type: String, trim: true },
    photos: { type: [String], default: [] },
    openHourMinutes: { type: Number, required: true, default: 8 * 60 },
    closeHourMinutes: { type: Number, required: true, default: 22 * 60 },
    minOrderXof: { type: Number, required: true, default: 1000, validate: { validator: Number.isInteger, message: "XOF entier requis" } },
    prepTimeMin: { type: Number, required: true, default: 20 },
    deliveryFeeXof: { type: Number, default: 500, validate: { validator: Number.isInteger, message: "XOF entier requis" } },
    acceptingOrders: { type: Boolean, default: true, index: true },
    lat: { type: Number },
    lng: { type: Number },
    ratingAvg: { type: Number, default: 0 },
    ratingCount: { type: Number, default: 0 },
    tiers: { type: [String], default: ["standard"] }, // standard | premium
  },
  { timestamps: true },
);

export type RestaurantDoc = HydratedDocument<InferSchemaType<typeof restaurantSchema>>;
export const Restaurant = model("Restaurant", restaurantSchema);

export function isOpenNow(r: Pick<RestaurantDoc, "openHourMinutes" | "closeHourMinutes" | "acceptingOrders">, at = new Date()): boolean {
  if (!r.acceptingOrders) return false;
  const mins = at.getHours() * 60 + at.getMinutes();
  return mins >= r.openHourMinutes && mins < r.closeHourMinutes;
}
