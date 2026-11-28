import { z } from "zod";

// Charge .env si présent (Node ≥20.12, aucune dépendance). Les variables
// déjà définies dans l'environnement ne sont pas écrasées.
try {
  process.loadEnvFile();
} catch {
  // .env absent — les variables d'environnement suffisent (CI, prod).
}

const envSchema = z.object({
  PORT: z.coerce.number().int().min(1).max(65535).default(4000),
  NODE_ENV: z.enum(["development", "test", "production"]).default("development"),
  MONGO_URI: z.string().min(1, "MONGO_URI est requis"),
  JWT_ACCESS_SECRET: z.string().min(32, "JWT_ACCESS_SECRET trop court (32+ chars)"),
  JWT_REFRESH_SECRET: z.string().min(32, "JWT_REFRESH_SECRET trop court (32+ chars)"),
  ACCESS_TOKEN_TTL: z.string().default("15m"),
  REFRESH_TOKEN_TTL_DAYS: z.coerce.number().int().positive().default(30),
  CORS_ORIGINS: z.string().default("*"),
});

export type Env = z.infer<typeof envSchema> & { corsOrigins: string[] };

function parseEnv(): Env {
  const parsed = envSchema.safeParse(process.env);
  if (!parsed.success) {
    const issues = parsed.error.issues
      .map((i) => `  - ${i.path.join(".")}: ${i.message}`)
      .join("\n");
    throw new Error(`Configuration invalide :\n${issues}`);
  }
  const env = parsed.data;
  return {
    ...env,
    corsOrigins: env.CORS_ORIGINS === "*" ? ["*"] : env.CORS_ORIGINS.split(",").map((o) => o.trim()),
  };
}

export const env = parseEnv();
