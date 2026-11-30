import { Schema, model, type HydratedDocument, type InferSchemaType } from "mongoose";

// Demande « devenir restaurateur » : un compte customer par demande.
// L'approbation côté admin crée le restaurant et promeut le compte.
const partnerRequestSchema = new Schema(
  {
    ownerId: { type: Schema.Types.ObjectId, ref: "User", required: true, unique: true, index: true },
    orgName: { type: String, required: true, trim: true },
    restaurantName: { type: String, required: true, trim: true },
    adminName: { type: String, required: true, trim: true },
    email: { type: String, required: true, trim: true, lowercase: true },
    phone: { type: String, trim: true },
    zoneId: { type: String, required: true, index: true },
    status: { type: String, enum: ["pending", "approved", "rejected"], required: true, default: "pending", index: true },
    reviewedAt: { type: Date },
  },
  { timestamps: true },
);

export type PartnerRequestDoc = HydratedDocument<InferSchemaType<typeof partnerRequestSchema>>;
export const PartnerRequest = model("PartnerRequest", partnerRequestSchema);
