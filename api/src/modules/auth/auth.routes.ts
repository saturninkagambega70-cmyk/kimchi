import { Router } from "express";
import rateLimit from "express-rate-limit";
import { loginSchema, refreshSchema, registerSchema } from "./auth.dto.js";
import { login, logout, refresh, register } from "./auth.service.js";
import { bodySchema, validate } from "../../middleware/validate.js";

export const authRouter = Router();

const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: 20,
  standardHeaders: "draft-8",
  legacyHeaders: false,
  message: { error: { code: "rate_limited", message: "Trop de tentatives, réessayez plus tard" } },
});

authRouter.post("/register", authLimiter, validate(bodySchema(registerSchema)), async (req, res, next) => {
  try {
    const result = await register(req.body, req.headers["user-agent"]);
    res.status(201).json(result);
  } catch (err) {
    next(err);
  }
});

authRouter.post("/login", authLimiter, validate(bodySchema(loginSchema)), async (req, res, next) => {
  try {
    const result = await login(req.body, req.headers["user-agent"]);
    res.json(result);
  } catch (err) {
    next(err);
  }
});

authRouter.post("/refresh", validate(bodySchema(refreshSchema)), async (req, res, next) => {
  try {
    const result = await refresh(req.body.refreshToken);
    res.json(result);
  } catch (err) {
    next(err);
  }
});

authRouter.post("/logout", validate(bodySchema(refreshSchema)), async (req, res, next) => {
  try {
    await logout(req.body.refreshToken);
    res.status(204).end();
  } catch (err) {
    next(err);
  }
});
