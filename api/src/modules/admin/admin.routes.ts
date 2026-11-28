import { Router } from "express";
import { z } from "zod";
import { requireAuth, requireRole } from "../auth/auth.middleware.js";
import { Restaurant } from "../catalog/restaurant.model.js";
import { MenuItem } from "../catalog/menu.model.js";
import { Order } from "../orders/order.model.js";
import { User } from "../auth/user.model.js";

export const adminRouter = Router();
adminRouter.use(requireAuth, requireRole("admin"));

adminRouter.get("/overview", async (_req, res, next) => {
  try {
    const [restaurants, items, users, ordersByStatus, revenue] = await Promise.all([
      Restaurant.countDocuments(),
      MenuItem.countDocuments(),
      User.countDocuments(),
      Order.aggregate([{ $group: { _id: "$status", count: { $sum: 1 } } }]),
      Order.aggregate([
        { $match: { status: { $in: ["delivered"] } } },
        { $group: { _id: null, total: { $sum: "$totalXof" } } },
      ]),
    ]);
    res.json({
      data: {
        restaurants,
        menuItems: items,
        users,
        ordersByStatus: Object.fromEntries(ordersByStatus.map((s) => [s._id, s.count])),
        deliveredRevenueXof: revenue[0]?.total ?? 0,
      },
    });
  } catch (err) { next(err); }
});

const patchRestaurant = z.object({
  acceptingOrders: z.boolean().optional(),
  name: z.string().trim().min(1).max(120).optional(),
  minOrderXof: z.number().int().min(0).optional(),
}).strict();

adminRouter.patch("/restaurants/:id", async (req, res, next) => {
  try {
    const parsed = patchRestaurant.safeParse(req.body);
    if (!parsed.success) {
      res.status(422).json({ error: { code: "unprocessable", message: "Validation échouée" } });
      return;
    }
    const r = await Restaurant.findByIdAndUpdate(req.params.id, { $set: parsed.data }, { new: true }).lean();
    if (!r) {
      res.status(404).json({ error: { code: "not_found", message: "Restaurant introuvable" } });
      return;
    }
    res.json({ data: r });
  } catch (err) { next(err); }
});
