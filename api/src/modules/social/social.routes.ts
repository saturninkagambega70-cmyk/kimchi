import { Router } from "express";
import { Types } from "mongoose";
import { z } from "zod";
import { Favorite } from "./favorite.model.js";
import { Address } from "./address.model.js";
import { requireAuth, requireRole } from "../auth/auth.middleware.js";
import { objectIdSchema } from "../auth/auth.dto.js";
import { notFound } from "../../lib/errors.js";
import { validate } from "../../middleware/validate.js";

export const socialRouter = Router();
socialRouter.use(requireAuth, requireRole("customer"));

// ── Favoris ──────────────────────────────────────────────────────────────
socialRouter.get("/favorites", async (req, res, next) => {
  try {
    const data = await Favorite.find({ userId: req.auth!.sub }).lean();
    res.json({ data });
  } catch (err) { next(err); }
});

const favSchema = z.object({
  restaurantId: objectIdSchema.optional(),
  menuItemId: objectIdSchema.optional(),
}).strict().refine((v) => (v.restaurantId ? 1 : 0) + (v.menuItemId ? 1 : 0) === 1, {
  message: "Exactement un de restaurantId / menuItemId",
});

socialRouter.post("/favorites", validate(favSchema), async (req, res, next) => {
  try {
    const doc = await Favorite.findOneAndUpdate(
      { userId: req.auth!.sub, ...pickTarget(req.body) },
      { $setOnInsert: { userId: new Types.ObjectId(req.auth!.sub), ...toIds(req.body) } },
      { upsert: true, new: true },
    ).lean();
    res.status(201).json({ data: doc });
  } catch (err) { next(err); }
});

function pickTarget(b: { restaurantId?: string; menuItemId?: string }) {
  return b.restaurantId ? { restaurantId: new Types.ObjectId(b.restaurantId) } : { menuItemId: new Types.ObjectId(b.menuItemId!) };
}
function toIds(b: { restaurantId?: string; menuItemId?: string }) {
  return b.restaurantId ? { restaurantId: new Types.ObjectId(b.restaurantId) } : { menuItemId: new Types.ObjectId(b.menuItemId!) };
}

socialRouter.delete("/favorites/:type/:id", async (req, res, next) => {
  try {
    const { type, id } = req.params;
    if (!["restaurant", "item"].includes(type) || !/^[0-9a-fA-F]{24}$/.test(id)) throw notFound();
    const field = type === "restaurant" ? "restaurantId" : "menuItemId";
    const r = await Favorite.deleteOne({ userId: req.auth!.sub, [field]: new Types.ObjectId(id) });
    if (r.deletedCount === 0) throw notFound("Favori introuvable");
    res.status(204).end();
  } catch (err) { next(err); }
});

// ── Adresses ─────────────────────────────────────────────────────────────
socialRouter.get("/addresses", async (req, res, next) => {
  try {
    res.json({ data: await Address.find({ userId: req.auth!.sub }).sort({ createdAt: 1 }).lean() });
  } catch (err) { next(err); }
});

const addressSchema = z.object({
  label: z.string().max(40).optional(),
  line: z.string().min(3).max(300),
  zoneId: z.string().max(60).optional(),
  lat: z.number().min(-90).max(90).optional(),
  lng: z.number().min(-180).max(180).optional(),
}).strict();

socialRouter.post("/addresses", validate(addressSchema), async (req, res, next) => {
  try {
    const doc = await Address.create({ userId: new Types.ObjectId(req.auth!.sub), ...req.body });
    res.status(201).json({ data: doc.toObject() });
  } catch (err) { next(err); }
});

socialRouter.delete("/addresses/:id", async (req, res, next) => {
  try {
    const r = await Address.deleteOne({ _id: req.params.id, userId: req.auth!.sub });
    if (r.deletedCount === 0) throw notFound("Adresse introuvable");
    res.status(204).end();
  } catch (err) { next(err); }
});
