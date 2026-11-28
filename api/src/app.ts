import cors from "cors";
import express from "express";
import helmet from "helmet";
import rateLimit from "express-rate-limit";
import { env } from "./config/env.js";
import { connectDb } from "./lib/db.js";
import { errorHandler } from "./lib/errors.js";
import { healthRouter } from "./modules/health/health.routes.js";

export function createApp() {
  const app = express();

  app.set("trust proxy", 1);
  app.use(helmet());
  app.use(cors({ origin: env.corsOrigins }));
  app.use(express.json({ limit: "100kb" }));

  // Rate limiting global souple ; /auth/* aura le sien plus strict au module auth.
  app.use(
    rateLimit({
      windowMs: 15 * 60 * 1000,
      limit: 300,
      standardHeaders: "draft-8",
      legacyHeaders: false,
    }),
  );

  app.use(healthRouter);

  // 404 uniforme
  app.use((_req, res) => {
    res.status(404).json({ error: { code: "not_found", message: "Route introuvable" } });
  });

  app.use(errorHandler);
  return app;
}

export async function startServer() {
  await connectDb();
  const app = createApp();
  app.listen(env.PORT, () => {
    console.log(`Kimchi API prête sur http://localhost:${env.PORT} (${env.NODE_ENV})`);
  });
}
