import { Router, type NextFunction, type Request, type Response } from "express";
import rateLimit from "express-rate-limit";
import { z } from "zod";
import { objectIdSchema } from "../auth/auth.dto.js";
import { requireAuth, requireRole } from "../auth/auth.middleware.js";
import { unauthorized } from "../../lib/errors.js";
import { ORDER_STATUSES } from "./order.model.js";
import {
  cancelGuestOrder,
  cancelOrder,
  createGuestOrder,
  createOrder,
  getGuestOrder,
  getOrder,
  listOrders,
  rateOrder,
  transitionStatus,
} from "./order.service.js";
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

// ── Commandes invitées (router PUBLIC, monté avant ordersRouter) ──────────
declare module "express-serve-static-core" {
  interface Request {
    guestToken?: string;
    guestOrder?: Awaited<ReturnType<typeof getGuestOrder>>;
  }
}

export const guestOrdersRouter = Router();

const guestLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 30,
  standardHeaders: "draft-8",
  legacyHeaders: false,
  message: { error: { code: "rate_limited", message: "Trop de tentatives, réessayez plus tard" } },
});
guestOrdersRouter.use(guestLimiter);

// Mêmes validations que createSchema, mais contact obligatoire pour un invité.
const guestCreateSchema = createSchema.extend({
  contactName: z.string().trim().min(1).max(80),
  contactPhone: z.string().trim().min(1).max(20),
});
// Corps optionnel : une annulation peut être envoyée sans body.
const guestCancelSchema = z.object({ reason: z.string().max(200).optional() }).strict().optional();

async function requireGuestToken(req: Request, _res: Response, next: NextFunction) {
  try {
    const header = req.headers["x-guest-token"];
    if (typeof header !== "string" || header.length === 0) throw unauthorized("Token invité requis");
    // Le service hash le token et vérifie le scope strict _id + hash : un
    // header absent donne 401, un token erroné donne 404 (pas de fuite).
    req.guestOrder = await getGuestOrder(header, String(req.params.id ?? ""));
    req.guestToken = header;
    next();
  } catch (err) {
    next(err);
  }
}

guestOrdersRouter.post("/guest", validate(bodySchema(guestCreateSchema)), async (req, res, next) => {
  try {
    const body = validated<ValidatedBody<z.infer<typeof guestCreateSchema>>>(req).body;
    res.status(201).json(await createGuestOrder(body));
  } catch (err) { next(err); }
});

guestOrdersRouter.get("/guest/:id", validate(paramsSchema(idParams)), requireGuestToken, async (req, res, next) => {
  try {
    res.json({ data: req.guestOrder });
  } catch (err) { next(err); }
});

guestOrdersRouter.post(
  "/guest/:id/cancel",
  validate(paramsSchema(idParams)),
  validate(bodySchema(guestCancelSchema)),
  requireGuestToken,
  async (req, res, next) => {
    try {
      const { id } = validated<ValidatedParams<z.infer<typeof idParams>>>(req).params;
      const body = validated<ValidatedBody<z.infer<typeof guestCancelSchema>>>(req).body;
      res.json({ data: await cancelGuestOrder(req.guestToken!, id, body?.reason) });
    } catch (err) { next(err); }
  },
);
