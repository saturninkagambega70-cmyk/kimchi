import { Router } from "express";
import { z } from "zod";
import { requireAuth, requireRole } from "../auth/auth.middleware.js";
import { Restaurant } from "../catalog/restaurant.model.js";
import { MenuItem } from "../catalog/menu.model.js";
import { Order } from "../orders/order.model.js";
import { User } from "../auth/user.model.js";
import { objectIdSchema } from "../auth/auth.dto.js";
import { notFound } from "../../lib/errors.js";
import { PartnerRequest } from "../partner/partner.model.js";
import { partnerListQuerySchema } from "../partner/partner.dto.js";
import { approveRequest } from "../partner/partner.service.js";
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
const restaurantParams = z.object({ id: objectIdSchema }).strict();

adminRouter.patch(
  "/restaurants/:id",
  validate(paramsSchema(restaurantParams)),
  validate(bodySchema(patchRestaurant)),
  async (req, res, next) => {
    try {
      const { id } = validated<ValidatedParams<z.infer<typeof restaurantParams>>>(req).params;
      const body = validated<ValidatedBody<z.infer<typeof patchRestaurant>>>(req).body;
      const restaurant = await Restaurant.findByIdAndUpdate(id, { $set: body }, { new: true, runValidators: true }).lean();
      if (!restaurant) throw notFound("Restaurant introuvable");
      res.json({ data: restaurant });
    } catch (err) { next(err); }
  },
);

// ── Demandes « devenir restaurateur » ─────────────────────────────────────
adminRouter.get(
  "/partner-requests",
  validate(querySchema(partnerListQuerySchema)),
  async (req, res, next) => {
    try {
      const { page, limit, status } = validated<ValidatedQuery<z.infer<typeof partnerListQuerySchema>>>(req).query;
      const [data, total] = await Promise.all([
        PartnerRequest.find({ status }).sort({ createdAt: -1 }).skip((page - 1) * limit).limit(limit).lean(),
        PartnerRequest.countDocuments({ status }),
      ]);
      res.json({ data, meta: { page, limit, total } });
    } catch (err) { next(err); }
  },
);

const partnerRequestParams = z.object({ id: objectIdSchema }).strict();

adminRouter.post(
  "/partner-requests/:id/approve",
  validate(paramsSchema(partnerRequestParams)),
  async (req, res, next) => {
    try {
      const { id } = validated<ValidatedParams<z.infer<typeof partnerRequestParams>>>(req).params;
      res.json({ data: await approveRequest(id) });
    } catch (err) { next(err); }
  },
);
