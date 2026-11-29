import { Router } from "express";
import { z } from "zod";
import { Zone } from "./zone.model.js";
import { Restaurant, isOpenNow } from "./restaurant.model.js";
import { MenuCategory, MenuItem } from "./menu.model.js";
import { validate } from "../../middleware/validate.js";
import { notFound } from "../../lib/errors.js";
import { objectIdSchema } from "../auth/auth.dto.js";
import { requireAuth, requireRole } from "../auth/auth.middleware.js";

export const catalogRouter = Router();

const patchOwnRestaurant = z
  .object({
    acceptingOrders: z.boolean().optional(),
    name: z.string().trim().min(1).max(120).optional(),
    minOrderXof: z.number().int().min(0).optional(),
  })
  .strict();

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

catalogRouter.get("/restaurants", validate(listQuery), async (req, res, next) => {
  try {
    const { zoneId, q, page, limit } = req.query as unknown as z.infer<typeof listQuery>;
    const filter: Record<string, unknown> = {};
    if (zoneId) filter.zoneId = zoneId;
    if (q) filter.name = { $regex: q.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"), $options: "i" };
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

// Restaurant (le sien uniquement) ou admin : ouverture/fermeture et réglages.
// Un restaurant qui vise un autre id reçoit 404 (anti-fuite d'existence).
catalogRouter.patch(
  "/restaurants/:id",
  requireAuth,
  requireRole("restaurant", "admin"),
  validate(z.object({ params: z.object({ id: objectIdSchema }).strict() })),
  validate(patchOwnRestaurant),
  async (req, res, next) => {
    try {
      const id = String(req.params.id);
      const auth = req.auth!;
      if (auth.role === "restaurant" && auth.restaurantId !== id) {
        throw notFound("Restaurant introuvable");
      }
      const restaurant = await Restaurant.findByIdAndUpdate(
        id,
        { $set: req.body },
        { new: true },
      ).lean();
      if (!restaurant) throw notFound("Restaurant introuvable");
      res.json({ data: restaurant });
    } catch (err) {
      next(err);
    }
  },
);

catalogRouter.get("/restaurants/:id", async (req, res, next) => {
  try {
    const restaurant = await Restaurant.findById(req.params.id).lean();
    if (!restaurant) throw notFound("Restaurant introuvable");
    const [categories, items] = await Promise.all([
      MenuCategory.find({ restaurantId: restaurant._id }).sort({ sortOrder: 1, name: 1 }).lean(),
      MenuItem.find({ restaurantId: restaurant._id, available: true }).sort({ name: 1 }).lean(),
    ]);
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
