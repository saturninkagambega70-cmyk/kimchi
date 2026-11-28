import { z } from "zod";

export const emailSchema = z.string().trim().toLowerCase().email().max(254);
export const passwordSchema = z.string().min(8, "8 caractères minimum").max(128);
export const objectIdSchema = z.string().regex(/^[0-9a-fA-F]{24}$/, "ObjectId invalide");

export const registerSchema = z
  .object({
    email: emailSchema,
    password: passwordSchema,
    name: z.string().trim().min(1).max(80),
    phone: z.string().trim().max(20).optional(),
    role: z.enum(["customer", "restaurant", "admin"]).optional(),
  })
  .strict();

export const loginSchema = z
  .object({ email: emailSchema, password: z.string().min(1).max(128) })
  .strict();

export const refreshSchema = z.object({ refreshToken: z.string().min(1) }).strict();

export type RegisterInput = z.infer<typeof registerSchema>;
export type LoginInput = z.infer<typeof loginSchema>;
