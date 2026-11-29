import { z } from "zod";
import { objectIdSchema } from "../auth/auth.dto.js";

// BR-06 : les montants XOF sont des entiers (jamais de float, jamais de centimes).
export const xofAmountSchema = z
  .number()
  .int("Montant XOF entier requis")
  .min(0)
  .max(100_000_000);

// Champs qu'un restaurant (ou l'admin) peut modifier.
export const restaurantUpdateSchema = z
  .object({
    name: z.string().trim().min(1).max(120).optional(),
    address: z.string().trim().min(3).max(300).optional(),
    phone: z.string().trim().max(20).optional(),
    acceptingOrders: z.boolean().optional(),
    minOrderXof: xofAmountSchema.optional(),
    deliveryFeeXof: xofAmountSchema.optional(),
    prepTimeMin: z.number().int().min(1).max(480).optional(),
    openHourMinutes: z.number().int().min(0).max(1439).optional(),
    closeHourMinutes: z.number().int().min(1).max(1440).optional(),
    photos: z.array(z.string().max(500)).max(10).optional(),
  })
  .strict()
  .refine((v) => v.openHourMinutes === undefined || v.closeHourMinutes === undefined || v.openHourMinutes < v.closeHourMinutes, {
    message: "L'heure d'ouverture doit précéder l'heure de fermeture",
    path: ["openHourMinutes"],
  });

export const restaurantIdParams = z.object({ id: objectIdSchema }).strict();
