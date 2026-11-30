import { Router } from "express";
import { Types } from "mongoose";
import { z } from "zod";
import { Favorite } from "./favorite.model.js";
import { Address } from "./address.model.js";
import { requireAuth, requireRole } from "../auth/auth.middleware.js";
import { objectIdSchema } from "../auth/auth.dto.js";
import { notFound } from "../../lib/errors.js";
import {
  bodySchema,
  paramsSchema,
  validate,
  validated,
  type ValidatedBody,
  type ValidatedParams,
} from "../../middleware/validate.js";

export const socialRouter = Router();
// Garde par route : ce router est monté sous `/api/v1`, donc un `use` global
// s'appliquerait AUSSI aux routes admin/partner montées ensuite (403 à tort).
const customer = [requireAuth, requireRole("customer")] as const;

// ── Favoris ──────────────────────────────────────────────────────────────
socialRouter.get("/favorites", ...customer, async (req, res, next) => {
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

socialRouter.post("/favorites", ...customer, validate(bodySchema(favSchema)), async (req, res, next) => {
  try {
    const body = validated<ValidatedBody<z.infer<typeof favSchema>>>(req).body;
    const target = body.restaurantId
      ? { restaurantId: new Types.ObjectId(body.restaurantId) }
      : { menuItemId: new Types.ObjectId(body.menuItemId!) };
    const doc = await Favorite.findOneAndUpdate(
      { userId: req.auth!.sub, ...target },
      { $setOnInsert: { userId: new Types.ObjectId(req.auth!.sub), ...target } },
      { upsert: true, new: true },
    ).lean();
    res.status(201).json({ data: doc });
  } catch (err) { next(err); }
});

const favoriteParams = z
  .object({ type: z.enum(["restaurant", "item"]), id: objectIdSchema })
  .strict();

socialRouter.delete("/favorites/:type/:id", ...customer, validate(paramsSchema(favoriteParams)), async (req, res, next) => {
  try {
    const { type, id } = validated<ValidatedParams<z.infer<typeof favoriteParams>>>(req).params;
    const field = type === "restaurant" ? "restaurantId" : "menuItemId";
    const r = await Favorite.deleteOne({ userId: req.auth!.sub, [field]: new Types.ObjectId(id) });
    if (r.deletedCount === 0) throw notFound("Favori introuvable");
    res.status(204).end();
  } catch (err) { next(err); }
});

// ── Adresses ─────────────────────────────────────────────────────────────
socialRouter.get("/addresses", ...customer, async (req, res, next) => {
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

socialRouter.post("/addresses", ...customer, validate(bodySchema(addressSchema)), async (req, res, next) => {
  try {
    const body = validated<ValidatedBody<z.infer<typeof addressSchema>>>(req).body;
    const doc = await Address.create({ userId: new Types.ObjectId(req.auth!.sub), ...body });
    res.status(201).json({ data: doc.toObject() });
  } catch (err) { next(err); }
});

const addressParams = z.object({ id: objectIdSchema }).strict();

socialRouter.delete("/addresses/:id", ...customer, validate(paramsSchema(addressParams)), async (req, res, next) => {
  try {
    const { id } = validated<ValidatedParams<z.infer<typeof addressParams>>>(req).params;
    const r = await Address.deleteOne({ _id: new Types.ObjectId(id), userId: req.auth!.sub });
    if (r.deletedCount === 0) throw notFound("Adresse introuvable");
    res.status(204).end();
  } catch (err) { next(err); }
});
