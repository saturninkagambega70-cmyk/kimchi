import { Router, type Request } from "express";
import { z } from "zod";
import { requireAuth, requireRole } from "../auth/auth.middleware.js";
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
import { assertRestaurantAccess } from "./ownership.js";
import {
  categoryParamsSchema,
  createCategorySchema,
  createItemSchema,
  itemParamsSchema,
  itemsQuerySchema,
  permanentQuerySchema,
  restaurantParamsSchema,
  updateCategorySchema,
  updateItemSchema,
} from "./menu.dto.js";
import {
  createCategory,
  createItem,
  deleteCategory,
  deleteItem,
  listCategories,
  listItems,
  updateCategory,
  updateItem,
} from "./menu.service.js";

// Monté sur /api/v1/restaurants/:id/menu avec mergeParams : le :id parent
// identifie toujours le restaurant du propriétaire authentifié.
export const menuRouter = Router({ mergeParams: true });
menuRouter.use(requireAuth, requireRole("restaurant", "admin"));

// Le :id parent est validé sur chaque route avant cet appel.
function requireOwner(req: Request): string {
  const { id } = validated<ValidatedParams<z.infer<typeof restaurantParamsSchema>>>(req).params;
  assertRestaurantAccess(req.auth!, id);
  return id;
}

// ── Catégories ────────────────────────────────────────────────────────────
menuRouter.get("/categories", validate(paramsSchema(restaurantParamsSchema)), async (req, res, next) => {
  try {
    const id = requireOwner(req);
    res.json({ data: await listCategories(id) });
  } catch (err) { next(err); }
});

menuRouter.post(
  "/categories",
  validate(paramsSchema(restaurantParamsSchema)),
  validate(bodySchema(createCategorySchema)),
  async (req, res, next) => {
    try {
      const id = requireOwner(req);
      const body = validated<ValidatedBody<z.infer<typeof createCategorySchema>>>(req).body;
      res.status(201).json({ data: await createCategory(id, body) });
    } catch (err) { next(err); }
  },
);

menuRouter.patch(
  "/categories/:categoryId",
  validate(paramsSchema(categoryParamsSchema)),
  validate(bodySchema(updateCategorySchema)),
  async (req, res, next) => {
    try {
      const id = requireOwner(req);
      const categoryId = String(req.params.categoryId);
      const body = validated<ValidatedBody<z.infer<typeof updateCategorySchema>>>(req).body;
      res.json({ data: await updateCategory(id, categoryId, body) });
    } catch (err) { next(err); }
  },
);

menuRouter.delete(
  "/categories/:categoryId",
  validate(paramsSchema(categoryParamsSchema)),
  validate(querySchema(permanentQuerySchema)),
  async (req, res, next) => {
    try {
      const id = requireOwner(req);
      const { permanent } = validated<ValidatedQuery<z.infer<typeof permanentQuerySchema>>>(req).query;
      const result = await deleteCategory(id, String(req.params.categoryId), permanent === "true");
      res.json({ data: result });
    } catch (err) { next(err); }
  },
);

// ── Plats ─────────────────────────────────────────────────────────────────
menuRouter.get(
  "/items",
  validate(paramsSchema(restaurantParamsSchema)),
  validate(querySchema(itemsQuerySchema)),
  async (req, res, next) => {
    try {
      const id = requireOwner(req);
      const { categoryId } = validated<ValidatedQuery<z.infer<typeof itemsQuerySchema>>>(req).query;
      res.json({ data: await listItems(id, categoryId) });
    } catch (err) { next(err); }
  },
);

menuRouter.post(
  "/items",
  validate(paramsSchema(restaurantParamsSchema)),
  validate(bodySchema(createItemSchema)),
  async (req, res, next) => {
    try {
      const id = requireOwner(req);
      const body = validated<ValidatedBody<z.infer<typeof createItemSchema>>>(req).body;
      res.status(201).json({ data: await createItem(id, body) });
    } catch (err) { next(err); }
  },
);

menuRouter.patch(
  "/items/:itemId",
  validate(paramsSchema(itemParamsSchema)),
  validate(bodySchema(updateItemSchema)),
  async (req, res, next) => {
    try {
      const id = requireOwner(req);
      const itemId = String(req.params.itemId);
      const body = validated<ValidatedBody<z.infer<typeof updateItemSchema>>>(req).body;
      res.json({ data: await updateItem(id, itemId, body) });
    } catch (err) { next(err); }
  },
);

menuRouter.delete(
  "/items/:itemId",
  validate(paramsSchema(itemParamsSchema)),
  validate(querySchema(permanentQuerySchema)),
  async (req, res, next) => {
    try {
      const id = requireOwner(req);
      const { permanent } = validated<ValidatedQuery<z.infer<typeof permanentQuerySchema>>>(req).query;
      const result = await deleteItem(id, String(req.params.itemId), permanent === "true");
      res.json({ data: result });
    } catch (err) { next(err); }
  },
);
