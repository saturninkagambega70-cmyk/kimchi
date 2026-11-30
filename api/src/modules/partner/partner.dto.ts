import { z } from "zod";

export const partnerRequestSchema = z
  .object({
    orgName: z.string().trim().min(1).max(120),
    restaurantName: z.string().trim().min(1).max(120),
    adminName: z.string().trim().min(1).max(80),
    email: z.string().trim().toLowerCase().email().max(254),
    phone: z.string().trim().max(20).optional(),
  })
  .strict();

export const partnerListQuerySchema = z
  .object({
    page: z.coerce.number().int().min(1).default(1),
    limit: z.coerce.number().int().min(1).max(50).default(20),
    status: z.enum(["pending", "approved", "rejected"]).default("pending"),
  })
  .strict();

export type PartnerRequestInput = z.infer<typeof partnerRequestSchema>;
