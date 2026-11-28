import { Router } from "express";
import { isDbConnected } from "../../lib/db.js";

export const healthRouter = Router();

healthRouter.get("/health", (_req, res) => {
  res.json({
    status: "ok",
    service: "kimchi-api",
    db: isDbConnected() ? "connected" : "disconnected",
    uptime: process.uptime(),
  });
});
