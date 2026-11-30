import cors from "cors";
import express from "express";
import helmet from "helmet";
import rateLimit from "express-rate-limit";
import { env } from "./config/env.js";
import { connectDb } from "./lib/db.js";
import { errorHandler } from "./lib/errors.js";
import { healthRouter } from "./modules/health/health.routes.js";
import { authRouter } from "./modules/auth/auth.routes.js";
import { catalogRouter } from "./modules/catalog/catalog.routes.js";
import { menuRouter } from "./modules/catalog/menu.routes.js";
import { ordersRouter } from "./modules/orders/order.routes.js";
import { guestOrdersRouter } from "./modules/orders/order.routes.js";
import { socialRouter } from "./modules/social/social.routes.js";
import { adminRouter } from "./modules/admin/admin.routes.js";
import { partnerRouter } from "./modules/partner/partner.routes.js";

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
  app.use("/api/v1/auth", authRouter);
  app.use("/api/v1", catalogRouter);
  app.use("/api/v1/restaurants/:id/menu", menuRouter);
  app.use("/api/v1/orders", guestOrdersRouter);
  app.use("/api/v1/orders", ordersRouter);
  app.use("/api/v1", socialRouter);
  app.use("/api/v1/partner", partnerRouter);
  app.use("/api/v1/admin", adminRouter);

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
