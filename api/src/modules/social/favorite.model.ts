import { Schema, model, type InferSchemaType, type HydratedDocument } from "mongoose";

// Favoris : exactement un de restaurantId / menuItemId.
const favoriteSchema = new Schema(
  {
    userId: { type: Schema.Types.ObjectId, ref: "User", required: true, index: true },
    restaurantId: { type: Schema.Types.ObjectId, ref: "Restaurant", index: true },
    menuItemId: { type: Schema.Types.ObjectId, ref: "MenuItem", index: true },
  },
  { timestamps: true },
);
favoriteSchema.index({ userId: 1, restaurantId: 1 }, { unique: true, sparse: true });
favoriteSchema.index({ userId: 1, menuItemId: 1 }, { unique: true, sparse: true });

export type FavoriteDoc = HydratedDocument<InferSchemaType<typeof favoriteSchema>>;
export const Favorite = model("Favorite", favoriteSchema);
