import { Router } from "express";
import { z } from "zod";
import { objectIdSchema } from "../auth/auth.dto.js";
import { requireAuth, requireRole } from "../auth/auth.middleware.js";
import { ORDER_STATUSES } from "./order.model.js";
import { cancelOrder, createOrder, getOrder, listOrders, rateOrder, transitionStatus } from "./order.service.js";
import { validate } from "../../middleware/validate.js";

export const ordersRouter = Router();
ordersRouter.use(requireAuth);

const pagination = z.object({
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(50).default(20),
  restaurantId: objectIdSchema.optional(),
}).strict();

const createSchema = z.object({
  restaurantId: objectIdSchema,
  items: z.array(z.object({
    menuItemId: objectIdSchema,
    qty: z.number().int().min(1).max(50),
    note: z.string().max(200).optional(),
  }).strict()).min(1).max(50),
  fulfillmentMode: z.enum(["delivery", "pickup"]),
  address: z.string().max(300).optional(),
  contactName: z.string().max(80).optional(),
  contactPhone: z.string().max(20).optional(),
  paymentMethod: z.enum(["cash", "mobile_money"]),
}).strict();

const statusSchema = z.object({ status: z.enum(ORDER_STATUSES) }).strict();
const cancelSchema = z.object({ reason: z.string().max(200).optional() }).strict();
const ratingSchema = z.object({
  score: z.number().int().min(1).max(5),
  comment: z.string().max(500).optional(),
}).strict();

ordersRouter.get("/", validate(pagination), async (req, res, next) => {
  try {
    const { page, limit, restaurantId } = req.query as unknown as z.infer<typeof pagination>;
    res.json(await listOrders(req.auth!, page, limit, restaurantId));
  } catch (err) { next(err); }
});

ordersRouter.post("/", requireRole("customer"), validate(createSchema), async (req, res, next) => {
  try {
    res.status(201).json({ data: await createOrder(req.auth!, req.body) });
  } catch (err) { next(err); }
});

ordersRouter.get("/:id", validate(z.object({}).strict()), async (req, res, next) => {
  try {
    res.json({ data: await getOrder(req.auth!, String(req.params.id)) });
  } catch (err) { next(err); }
});

ordersRouter.patch("/:id/status", requireRole("restaurant", "admin"), validate(statusSchema), async (req, res, next) => {
  try {
    res.json({ data: await transitionStatus(req.auth!, String(req.params.id), req.body.status) });
  } catch (err) { next(err); }
});

ordersRouter.post("/:id/cancel", validate(cancelSchema), async (req, res, next) => {
  try {
    res.json({ data: await cancelOrder(req.auth!, String(req.params.id), req.body.reason) });
  } catch (err) { next(err); }
});

ordersRouter.post("/:id/rating", requireRole("customer"), validate(ratingSchema), async (req, res, next) => {
  try {
    res.status(201).json({ data: await rateOrder(req.auth!, String(req.params.id), req.body.score, req.body.comment) });
  } catch (err) { next(err); }
});
