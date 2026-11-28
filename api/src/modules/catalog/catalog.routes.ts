import { Router } from "express";
import { z } from "zod";
import { Zone } from "./zone.model.js";
import { Restaurant, isOpenNow } from "./restaurant.model.js";
import { MenuCategory, MenuItem } from "./menu.model.js";
import { validate } from "../../middleware/validate.js";
import { notFound } from "../../lib/errors.js";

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
