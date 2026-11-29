import { Router } from "express";
import { z } from "zod";
import { objectIdSchema } from "../auth/auth.dto.js";
import { requireAuth, requireRole } from "../auth/auth.middleware.js";
import { ORDER_STATUSES } from "./order.model.js";
import { cancelOrder, createOrder, getOrder, listOrders, rateOrder, transitionStatus } from "./order.service.js";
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
const idParams = z.object({ id: objectIdSchema }).strict();

ordersRouter.get("/", validate(querySchema(pagination)), async (req, res, next) => {
  try {
    const { page, limit, restaurantId } = validated<ValidatedQuery<z.infer<typeof pagination>>>(req).query;
    res.json(await listOrders(req.auth!, page, limit, restaurantId));
  } catch (err) { next(err); }
});

ordersRouter.post("/", requireRole("customer"), validate(bodySchema(createSchema)), async (req, res, next) => {
  try {
    const body = validated<ValidatedBody<z.infer<typeof createSchema>>>(req).body;
    res.status(201).json({ data: await createOrder(req.auth!, body) });
  } catch (err) { next(err); }
});

ordersRouter.get("/:id", validate(paramsSchema(idParams)), async (req, res, next) => {
  try {
    const { id } = validated<ValidatedParams<z.infer<typeof idParams>>>(req).params;
    res.json({ data: await getOrder(req.auth!, id) });
  } catch (err) { next(err); }
});

ordersRouter.patch("/:id/status", requireRole("restaurant", "admin"), validate(paramsSchema(idParams)), validate(bodySchema(statusSchema)), async (req, res, next) => {
  try {
    const { id } = validated<ValidatedParams<z.infer<typeof idParams>>>(req).params;
    const { status } = validated<ValidatedBody<z.infer<typeof statusSchema>>>(req).body;
    res.json({ data: await transitionStatus(req.auth!, id, status) });
  } catch (err) { next(err); }
});

ordersRouter.post("/:id/cancel", validate(paramsSchema(idParams)), validate(bodySchema(cancelSchema)), async (req, res, next) => {
  try {
    const { id } = validated<ValidatedParams<z.infer<typeof idParams>>>(req).params;
    const { reason } = validated<ValidatedBody<z.infer<typeof cancelSchema>>>(req).body;
    res.json({ data: await cancelOrder(req.auth!, id, reason) });
  } catch (err) { next(err); }
});

ordersRouter.post("/:id/rating", requireRole("customer"), validate(paramsSchema(idParams)), validate(bodySchema(ratingSchema)), async (req, res, next) => {
  try {
    const { id } = validated<ValidatedParams<z.infer<typeof idParams>>>(req).params;
    const { score, comment } = validated<ValidatedBody<z.infer<typeof ratingSchema>>>(req).body;
    res.status(201).json({ data: await rateOrder(req.auth!, id, score, comment) });
  } catch (err) { next(err); }
});
