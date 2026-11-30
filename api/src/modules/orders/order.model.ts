import { Schema, model, type InferSchemaType, type HydratedDocument } from "mongoose";

export const ORDER_STATUSES = [
  "placed",
  "accepted",
  "preparing",
  "ready",
  "picked_up",
  "delivered",
  "cancelled",
] as const;
export type OrderStatus = (typeof ORDER_STATUSES)[number];

// Machine à états pure — transitions autorisées + acteur requis.
// customer : cancel tant que placed. guest : cancel sa propre commande tant
// que placed. restaurant : avance ses commandes. admin : tout.
// delivered/cancelled = terminaux.
export type OrderActor = "customer" | "guest" | "restaurant" | "admin";

const TRANSITIONS: Record<OrderStatus, Partial<Record<OrderStatus, Array<OrderActor>>>> = {
  placed: {
    accepted: ["restaurant", "admin"],
    cancelled: ["customer", "guest", "restaurant", "admin"],
  },
  accepted: { preparing: ["restaurant", "admin"], cancelled: ["restaurant", "admin"] },
  preparing: { ready: ["restaurant", "admin"], cancelled: ["restaurant", "admin"] },
  ready: { picked_up: ["restaurant", "admin"], cancelled: ["admin"] },
  picked_up: { delivered: ["restaurant", "admin"] },
  delivered: {},
  cancelled: {},
};

export function canTransition(from: OrderStatus, to: OrderStatus, actor: OrderActor): boolean {
  return (TRANSITIONS[from]?.[to] ?? []).includes(actor);
}

const orderItemSchema = new Schema(
  {
    menuItemId: { type: Schema.Types.ObjectId, ref: "MenuItem", required: true },
    name: { type: String, required: true }, // snapshot
    qty: { type: Number, required: true, min: 1 },
    unitPriceXof: { type: Number, required: true, min: 0 }, // snapshot
    note: { type: String, trim: true },
  },
  { _id: false },
);

const statusEventSchema = new Schema(
  {
    status: { type: String, enum: ORDER_STATUSES, required: true },
    at: { type: Date, default: Date.now },
    by: { type: String, required: true }, // userId
  },
  { _id: false },
);

const orderSchema = new Schema(
  {
    orderNumber: { type: String, required: true, unique: true },
    // Null pour une commande invitée : elle n'a pas encore de User.
    // Le claim (création de compte) renseigne ce champ et retire le hash.
    customerId: { type: Schema.Types.ObjectId, ref: "User", default: null, index: true },
    // Secret de récupération invité : SHA-256 du token opaque, jamais renvoyé.
    guestTokenHash: { type: String, index: true, sparse: true, select: false },
    restaurantId: { type: Schema.Types.ObjectId, ref: "Restaurant", required: true, index: true },
    items: { type: [orderItemSchema], required: true },
    status: { type: String, enum: ORDER_STATUSES, required: true, default: "placed", index: true },
    fulfillmentMode: { type: String, enum: ["delivery", "pickup"], required: true },
    address: { type: String },
    contactName: { type: String },
    contactPhone: { type: String },
    subtotalXof: { type: Number, required: true },
    deliveryFeeXof: { type: Number, default: 0 },
    totalXof: { type: Number, required: true },
    paymentMethod: { type: String, enum: ["cash", "mobile_money"], required: true },
    statusHistory: { type: [statusEventSchema], default: [] },
    cancelReason: { type: String },
    rating: {
      score: { type: Number, min: 1, max: 5 },
      comment: { type: String },
      at: { type: Date },
    },
  },
  { timestamps: true },
);
orderSchema.index({ placedAt: -1 });
orderSchema.index({ customerId: 1, placedAt: -1 });
orderSchema.index({ restaurantId: 1, status: 1, placedAt: -1 });

export type OrderDoc = HydratedDocument<InferSchemaType<typeof orderSchema>>;
export const Order = model("Order", orderSchema);
