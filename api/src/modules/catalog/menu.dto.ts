import { z } from "zod";
import { objectIdSchema } from "../auth/auth.dto.js";
import { xofAmountSchema } from "./catalog.dto.js";

const nameSchema = z.string().trim().min(1).max(120);
const descriptionSchema = z.string().trim().max(500);
const sortOrderSchema = z.number().int().min(0).max(1000);
const ingredientsSchema = z.array(z.string().trim().min(1).max(80)).max(30);

export const categoryParamsSchema = z
  .object({ id: objectIdSchema, categoryId: objectIdSchema })
  .strict();
export const itemParamsSchema = z
  .object({ id: objectIdSchema, itemId: objectIdSchema })
  .strict();
export const restaurantParamsSchema = z.object({ id: objectIdSchema }).strict();

export const permanentQuerySchema = z
  .object({ permanent: z.enum(["true", "false"]).default("false") })
  .strict();

export const itemsQuerySchema = z
  .object({ categoryId: objectIdSchema.optional() })
  .strict();

export const createCategorySchema = z
  .object({ name: nameSchema, sortOrder: sortOrderSchema.optional() })
  .strict();

export const updateCategorySchema = z
  .object({ name: nameSchema.optional(), sortOrder: sortOrderSchema.optional(), active: z.boolean().optional() })
  .strict()
  .refine((v) => Object.keys(v).length > 0, "Au moins un champ à modifier");

export const createItemSchema = z
  .object({
    categoryId: objectIdSchema,
    name: nameSchema,
    description: descriptionSchema.optional(),
    priceXof: xofAmountSchema,
    available: z.boolean().optional(),
    photo: z.string().max(500).optional(),
    ingredients: ingredientsSchema.optional(),
  })
  .strict();

export const updateItemSchema = z
  .object({
    categoryId: objectIdSchema.optional(),
    name: nameSchema.optional(),
    description: descriptionSchema.optional(),
    priceXof: xofAmountSchema.optional(),
    available: z.boolean().optional(),
    photo: z.string().max(500).optional(),
    ingredients: ingredientsSchema.optional(),
  })
  .strict()
  .refine((v) => Object.keys(v).length > 0, "Au moins un champ à modifier");
