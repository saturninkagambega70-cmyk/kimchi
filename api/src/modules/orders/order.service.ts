import { Types } from "mongoose";
import { conflict, forbidden, notFound, unprocessable } from "../../lib/errors.js";
import { MenuItem } from "../catalog/menu.model.js";
import { Restaurant, isOpenNow } from "../catalog/restaurant.model.js";
import { canTransition, Order, type OrderStatus } from "./order.model.js";
import {
  generateOrderAccessToken,
  hashOrderAccessToken,
  type AccessTokenPayload,
} from "../auth/tokens.js";

export interface OrderItemInput {
  menuItemId: string;
  qty: number;
  note?: string | undefined;
}

export interface CreateOrderInput {
  restaurantId: string;
  items: OrderItemInput[];
  fulfillmentMode: "delivery" | "pickup";
  address?: string | undefined;
  contactName?: string | undefined;
  contactPhone?: string | undefined;
  paymentMethod: "cash" | "mobile_money";
}

interface PreparedOrder {
  restaurantId: Types.ObjectId;
  items: Array<{
    menuItemId: Types.ObjectId;
    name: string;
    qty: number;
    unitPriceXof: number;
    note?: string;
  }>;
  subtotalXof: number;
  deliveryFeeXof: number;
}

let orderSeq = 0;
async function nextOrderNumber(): Promise<string> {
  // KH-YYYYMMDD-XXXX based on count+random — simple, unique via index
  const d = new Date();
  const ymd = `${d.getFullYear()}${String(d.getMonth() + 1).padStart(2, "0")}${String(d.getDate()).padStart(2, "0")}`;
  orderSeq = (orderSeq + 1) % 10000;
  return `KH-${ymd}-${String(orderSeq).padStart(4, "0")}-${Math.floor(Math.random() * 900 + 100)}`;
}

// Validations et calculs partagés entre commande authentifiée et commande
// invitée : restaurant ouvert, plats existants/disponibles, prix recalculés
// côté serveur, minimum et frais de livraison. Aucun prix du client.
async function prepareOrder(input: CreateOrderInput): Promise<PreparedOrder> {
  const restaurant = await Restaurant.findById(input.restaurantId);
  if (!restaurant) throw notFound("Restaurant introuvable");
  if (!isOpenNow(restaurant as never)) throw conflict("Ce restaurant ne prend pas de commande actuellement");
  if (input.fulfillmentMode === "delivery" && !input.address?.trim()) {
    throw unprocessable("Adresse de livraison requise", { field: "address" });
  }

  const itemIds = input.items.map((i) => new Types.ObjectId(i.menuItemId));
  const menuItems = await MenuItem.find({ _id: { $in: itemIds }, restaurantId: restaurant._id, available: true });
  if (menuItems.length !== itemIds.length) {
    throw unprocessable("Un ou plusieurs plats sont indisponibles", { field: "items" });
  }
  const byId = new Map(menuItems.map((m) => [m._id.toString(), m]));
  const items = input.items.map((i) => {
    const m = byId.get(i.menuItemId)!;
    return {
      menuItemId: m._id,
      name: m.name,
      qty: i.qty,
      unitPriceXof: m.priceXof,
      ...(i.note ? { note: i.note } : {}),
    };
  });
  const subtotalXof = items.reduce((s, i) => s + i.qty * i.unitPriceXof, 0);
  if (subtotalXof < restaurant.minOrderXof) {
    throw unprocessable(`Commande minimum : ${restaurant.minOrderXof} FCFA`, { field: "items", minOrderXof: restaurant.minOrderXof });
  }
  const deliveryFeeXof = input.fulfillmentMode === "delivery" ? (restaurant.deliveryFeeXof ?? 0) : 0;
  return { restaurantId: restaurant._id, items, subtotalXof, deliveryFeeXof };
}

// Le hash du token invité est un secret : il ne doit jamais sortir du service.
function publicOrder<T extends object>(order: T): Omit<T, "guestTokenHash"> {
  const copy = { ...order } as unknown as Record<string, unknown>;
  delete copy.guestTokenHash;
  return copy as Omit<T, "guestTokenHash">;
}

export async function createOrder(customer: AccessTokenPayload, input: CreateOrderInput) {
  const prepared = await prepareOrder(input);
  const order = await Order.create({
    orderNumber: await nextOrderNumber(),
    customerId: new Types.ObjectId(customer.sub),
    restaurantId: prepared.restaurantId,
    items: prepared.items,
    status: "placed",
    fulfillmentMode: input.fulfillmentMode,
    ...(input.address ? { address: input.address } : {}),
    ...(input.contactName ? { contactName: input.contactName } : {}),
    ...(input.contactPhone ? { contactPhone: input.contactPhone } : {}),
    subtotalXof: prepared.subtotalXof,
    deliveryFeeXof: prepared.deliveryFeeXof,
    totalXof: prepared.subtotalXof + prepared.deliveryFeeXof,
    paymentMethod: input.paymentMethod,
    statusHistory: [{ status: "placed", by: customer.sub }],
  });
  return order.toObject();
}

export async function createGuestOrder(input: CreateOrderInput) {
  if (!input.contactName?.trim()) {
    throw unprocessable("Nom de contact requis", { field: "contactName" });
  }
  if (!input.contactPhone?.trim()) {
    throw unprocessable("Téléphone de contact requis", { field: "contactPhone" });
  }
  const prepared = await prepareOrder(input);
  const guestToken = generateOrderAccessToken();
  const order = await Order.create({
    orderNumber: await nextOrderNumber(),
    customerId: null,
    guestTokenHash: hashOrderAccessToken(guestToken),
    restaurantId: prepared.restaurantId,
    items: prepared.items,
    status: "placed",
    fulfillmentMode: input.fulfillmentMode,
    ...(input.address ? { address: input.address } : {}),
    contactName: input.contactName,
    contactPhone: input.contactPhone,
    subtotalXof: prepared.subtotalXof,
    deliveryFeeXof: prepared.deliveryFeeXof,
    totalXof: prepared.subtotalXof + prepared.deliveryFeeXof,
    paymentMethod: input.paymentMethod,
    statusHistory: [{ status: "placed", by: "guest" }],
  });
  // Le token en clair n'apparaît QUE dans cette réponse ; le hash reste en DB.
  return { order: publicOrder(order.toObject()), guestToken };
}

// Scope strict : _id + hash du token (+ absence de customerId). Aucune fuite
// d'existence : token absent, erroné ou commande déjà claimée → 404.
export async function getGuestOrder(token: string, id: string) {
  const order = await Order.findOne({
    _id: id,
    customerId: null,
    guestTokenHash: hashOrderAccessToken(token),
  }).lean();
  if (!order) throw notFound("Commande introuvable");
  return order;
}

export async function cancelGuestOrder(token: string, id: string, reason?: string) {
  const order = await getGuestOrder(token, id);
  if (!canTransition(order.status as OrderStatus, "cancelled", "guest")) {
    throw conflict(`Transition ${order.status} → cancelled non autorisée`);
  }
  return Order.findOneAndUpdate(
    { _id: id, customerId: null, guestTokenHash: hashOrderAccessToken(token) },
    {
      $set: { status: "cancelled", ...(reason ? { cancelReason: reason } : {}) },
      $push: { statusHistory: { status: "cancelled", by: "guest" } },
    },
    { new: true },
  ).lean();
}

// Récupération des commandes invitées à la création d'un compte. Les tokens
// invalides sont ignorés silencieusement ; un token consommé ne marche plus.
export async function claimGuestOrders(userId: string, tokens: string[]): Promise<{ claimed: number }> {
  const customerId = new Types.ObjectId(userId);
  let claimed = 0;
  for (const token of tokens) {
    const result = await Order.updateOne(
      { customerId: null, guestTokenHash: hashOrderAccessToken(token) },
      { $set: { customerId }, $unset: { guestTokenHash: 1 } },
    );
    if (result.matchedCount > 0) claimed++;
  }
  return { claimed };
}

function actorFor(auth: AccessTokenPayload): "customer" | "restaurant" | "admin" {
  return auth.role === "admin" ? "admin" : auth.role === "restaurant" ? "restaurant" : "customer";
}

export async function listOrders(auth: AccessTokenPayload, page: number, limit: number, restaurantId?: string) {
  const filter: Record<string, unknown> = {};
  if (auth.role === "customer") filter.customerId = new Types.ObjectId(auth.sub);
  else if (auth.role === "restaurant") {
    if (!auth.restaurantId) return { data: [], meta: { page, limit, total: 0 } };
    filter.restaurantId = new Types.ObjectId(auth.restaurantId);
  } else if (restaurantId) filter.restaurantId = new Types.ObjectId(restaurantId);
  const [data, total] = await Promise.all([
    Order.find(filter).sort({ placedAt: -1 }).skip((page - 1) * limit).limit(limit).lean(),
    Order.countDocuments(filter),
  ]);
  return { data, meta: { page, limit, total } };
}

async function findScopedOrder(auth: AccessTokenPayload, id: string) {
  const order = await Order.findById(id).lean();
  if (!order) throw notFound("Commande introuvable");
  const actor = actorFor(auth);
  const owner =
    actor === "admin" ||
    (actor === "customer" && order.customerId?.toString() === auth.sub) ||
    (actor === "restaurant" && auth.restaurantId === order.restaurantId.toString());
  if (!owner) throw notFound("Commande introuvable"); // 404, pas 403 : ne pas fuiter
  return { order, actor };
}

export async function getOrder(auth: AccessTokenPayload, id: string) {
  const { order } = await findScopedOrder(auth, id);
  return order;
}

export async function transitionStatus(auth: AccessTokenPayload, id: string, to: OrderStatus) {
  const { order, actor } = await findScopedOrder(auth, id);
  const from = order.status as OrderStatus;
  if (!canTransition(from, to, actor)) {
    throw conflict(`Transition ${from} → ${to} non autorisée`);
  }
  const updated = await Order.findByIdAndUpdate(
    order._id,
    {
      $set: { status: to },
      $push: { statusHistory: { status: to, by: auth.sub } },
    },
    { new: true },
  ).lean();
  return updated;
}

export async function cancelOrder(auth: AccessTokenPayload, id: string, reason?: string) {
  return transitionStatus(auth, id, "cancelled").then(async (o) => {
    if (reason) await Order.updateOne({ _id: o!._id }, { $set: { cancelReason: reason } });
    return o;
  });
}

export async function rateOrder(auth: AccessTokenPayload, id: string, score: number, comment?: string) {
  const { order, actor } = await findScopedOrder(auth, id);
  if (actor !== "customer" || order.customerId?.toString() !== auth.sub) throw forbidden();
  if (order.status !== "delivered") throw conflict("Seule une commande livrée peut être notée");
  if (order.rating?.score) throw conflict("Commande déjà notée");
  const updated = await Order.findByIdAndUpdate(
    order._id,
    { $set: { "rating.score": score, "rating.comment": comment, "rating.at": new Date() } },
    { new: true },
  ).lean();
  // Recalcule la moyenne du restaurant
  const stats = await Order.aggregate([
    { $match: { restaurantId: order.restaurantId, "rating.score": { $exists: true } } },
    { $group: { _id: null, avg: { $avg: "$rating.score" }, count: { $sum: 1 } } },
  ]);
  if (stats[0]) {
    await Restaurant.updateOne(
      { _id: order.restaurantId },
      { $set: { ratingAvg: Math.round(stats[0].avg * 10) / 10, ratingCount: stats[0].count } },
    );
  }
  return updated;
}
