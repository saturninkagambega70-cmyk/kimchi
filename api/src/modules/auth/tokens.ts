import { createHash, randomBytes } from "node:crypto";
import jwt, { type SignOptions } from "jsonwebtoken";
import { env } from "../../config/env.js";

export interface AccessTokenPayload {
  sub: string; // userId
  role: string;
  restaurantId?: string;
}

export function signAccessToken(payload: AccessTokenPayload): string {
  return jwt.sign(payload, env.JWT_ACCESS_SECRET, {
    expiresIn: env.ACCESS_TOKEN_TTL as Exclude<SignOptions["expiresIn"], undefined>,
    issuer: "kimchi-api",
    audience: "kimchi-app",
  });
}

export function verifyAccessToken(token: string): AccessTokenPayload {
  const decoded = jwt.verify(token, env.JWT_ACCESS_SECRET, {
    issuer: "kimchi-api",
    audience: "kimchi-app",
  });
  if (typeof decoded === "string" || typeof decoded.sub !== "string") {
    throw new Error("Token invalide");
  }
  return decoded as AccessTokenPayload;
}

export function generateRefreshToken(): string {
  return randomBytes(48).toString("base64url");
}

export function hashRefreshToken(token: string): string {
  return createHash("sha256").update(token).digest("hex");
}

// Token opaque de récupération d'une commande invitée. Rien à voir avec les
// secrets JWT : il est généré aléatoirement et seul son hash est persisté.
export function generateOrderAccessToken(): string {
  return randomBytes(32).toString("base64url");
}

export function hashOrderAccessToken(token: string): string {
  return createHash("sha256").update(token).digest("hex");
}
