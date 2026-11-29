import { Router } from "express";
import { z } from "zod";
import { Zone } from "./zone.model.js";
import { Restaurant, isOpenNow } from "./restaurant.model.js";
import { MenuCategory, MenuItem } from "./menu.model.js";
import {
  bodySchema,
  paramsSchema,
  querySchema,
  validate,
  validated,
  type ValidatedBody,
  type ValidatedParams,
  type ValidatedQuery,
} from "../../middleware/validate.js";
import { notFound } from "../../lib/errors.js";
import { assertRestaurantAccess } from "./ownership.js";
import { restaurantIdParams, restaurantUpdateSchema } from "./catalog.dto.js";
import { requireAuth, requireRole } from "../auth/auth.middleware.js";

export const catalogRouter = Router();

const listQuery = z
  .object({
    zoneId: z.string().trim().max(60).optional(),
    q: z.string().trim().max(80).optional(),
    page: z.coerce.number().int().min(1).default(1),
    limit: z.coerce.number().int().min(1).max(50).default(20),
  })
  .strict();

catalogRouter.get("/zones", async (_req, res, next) => {
  try {
    const zones = await Zone.find({ active: true }).sort({ name: 1 }).lean();
    res.json({ data: zones });
  } catch (err) {
    next(err);
  }
});

catalogRouter.get("/restaurants", validate(querySchema(listQuery)), async (req, res, next) => {
  try {
    const { zoneId, q, page, limit } = validated<ValidatedQuery<z.infer<typeof listQuery>>>(req).query;
    const filter: Record<string, unknown> = {};
    if (zoneId !== undefined) filter.zoneId = zoneId;
    if (q !== undefined) filter.name = { $regex: q.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"), $options: "i" };
    const [items, total] = await Promise.all([
      Restaurant.find(filter)
        .sort({ ratingAvg: -1, name: 1 })
        .skip((page - 1) * limit)
        .limit(limit)
        .lean(),
      Restaurant.countDocuments(filter),
    ]);
    res.json({
      data: items.map((r) => ({ ...r, openNow: isOpenNow(r as never) })),
      meta: { page, limit, total },
    });
  } catch (err) {
    next(err);
  }
});

// Restaurant (le sien uniquement) ou admin : réglages et ouverture/fermeture.
// Un restaurateur qui vise un autre id reçoit 404 (anti-fuite d'existence).
catalogRouter.patch(
  "/restaurants/:id",
  requireAuth,
  requireRole("restaurant", "admin"),
  validate(paramsSchema(restaurantIdParams)),
  validate(bodySchema(restaurantUpdateSchema)),
  async (req, res, next) => {
    try {
      const { id } = validated<ValidatedParams<z.infer<typeof restaurantIdParams>>>(req).params;
      assertRestaurantAccess(req.auth!, id);
      const body = validated<ValidatedBody<z.infer<typeof restaurantUpdateSchema>>>(req).body;
      const restaurant = await Restaurant.findByIdAndUpdate(
        id,
        { $set: body },
        { new: true, runValidators: true },
      ).lean();
      if (!restaurant) throw notFound("Restaurant introuvable");
      res.json({ data: restaurant });
    } catch (err) {
      next(err);
    }
  },
);

catalogRouter.get("/restaurants/:id", validate(paramsSchema(restaurantIdParams)), async (req, res, next) => {
  try {
    const { id } = validated<ValidatedParams<z.infer<typeof restaurantIdParams>>>(req).params;
    const restaurant = await Restaurant.findById(id).lean();
    if (!restaurant) throw notFound("Restaurant introuvable");
    // Le menu public n'expose que les catégories actives et les plats dispos.
    const categories = await MenuCategory.find({ restaurantId: restaurant._id, active: { $ne: false } })
      .sort({ sortOrder: 1, name: 1 })
      .lean();
    const activeIds = categories.map((c) => c._id);
    const items = await MenuItem.find({ restaurantId: restaurant._id, available: true, categoryId: { $in: activeIds } })
      .sort({ name: 1 })
      .lean();
    res.json({
      data: {
        ...restaurant,
        openNow: isOpenNow(restaurant as never),
        menu: { categories, items },
      },
    });
  } catch (err) {
    next(err);
  }
});
