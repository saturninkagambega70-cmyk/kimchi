import { Schema, model, type InferSchemaType, type HydratedDocument } from "mongoose";

const addressSchema = new Schema(
  {
    userId: { type: Schema.Types.ObjectId, ref: "User", required: true, index: true },
    label: { type: String, trim: true }, // ex: "Maison", "Bureau"
    line: { type: String, required: true, trim: true },
    zoneId: { type: String, trim: true },
    lat: { type: Number },
    lng: { type: Number },
  },
  { timestamps: true },
);

export type AddressDoc = HydratedDocument<InferSchemaType<typeof addressSchema>>;
export const Address = model("Address", addressSchema);
