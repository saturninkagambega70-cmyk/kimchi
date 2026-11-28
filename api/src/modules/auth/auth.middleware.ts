import type { NextFunction, Request, Response } from "express";
import type { AccessTokenPayload } from "./tokens.js";
import { payloadFromHeader } from "./auth.service.js";
import { forbidden, unauthorized } from "../../lib/errors.js";
import type { UserRole } from "./user.model.js";

declare module "express-serve-static-core" {
  interface Request {
    auth?: AccessTokenPayload;
  }
}

export function requireAuth(req: Request, _res: Response, next: NextFunction) {
  try {
    req.auth = payloadFromHeader(req.headers.authorization);
    next();
  } catch (err) {
    next(err);
  }
}

export function requireRole(...roles: UserRole[]) {
  return (req: Request, _res: Response, next: NextFunction) => {
    if (!req.auth) return next(unauthorized());
    if (!roles.includes(req.auth.role as UserRole)) return next(forbidden());
    next();
  };
}
