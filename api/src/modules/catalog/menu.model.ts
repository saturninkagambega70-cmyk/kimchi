import { Schema, model, type InferSchemaType, type HydratedDocument } from "mongoose";

const menuCategorySchema = new Schema(
  {
    restaurantId: { type: Schema.Types.ObjectId, ref: "Restaurant", required: true, index: true },
    name: { type: String, required: true, trim: true },
    sortOrder: { type: Number, default: 0 },
    active: { type: Boolean, default: true, index: true }, // désactivation douce (DELETE)
  },
  { timestamps: true },
);
menuCategorySchema.index({ restaurantId: 1, sortOrder: 1 });
export type MenuCategoryDoc = HydratedDocument<InferSchemaType<typeof menuCategorySchema>>;
export const MenuCategory = model("MenuCategory", menuCategorySchema);

const menuItemSchema = new Schema(
  {
    restaurantId: { type: Schema.Types.ObjectId, ref: "Restaurant", required: true, index: true },
    categoryId: { type: Schema.Types.ObjectId, ref: "MenuCategory", required: true, index: true },
    name: { type: String, required: true, trim: true, index: "text" },
    description: { type: String, trim: true },
    priceXof: { type: Number, required: true, min: 0, validate: { validator: Number.isInteger, message: "Prix XOF entier requis" } }, // BR-06
    available: { type: Boolean, default: true },
    photo: { type: String },
    ingredients: { type: [String], default: [] },
  },
  { timestamps: true },
);
export type MenuItemDoc = HydratedDocument<InferSchemaType<typeof menuItemSchema>>;
export const MenuItem = model("MenuItem", menuItemSchema);
