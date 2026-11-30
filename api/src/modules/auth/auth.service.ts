import argon2 from "argon2";
import { env } from "../../config/env.js";
import { conflict, unauthorized } from "../../lib/errors.js";
import { Session, User, type UserDoc, type UserRole } from "./user.model.js";
import {
  generateRefreshToken,
  hashRefreshToken,
  signAccessToken,
  verifyAccessToken,
  type AccessTokenPayload,
} from "./tokens.js";
import type { LoginInput, RegisterInput } from "./auth.dto.js";
import { claimGuestOrders as claimOrders } from "../orders/order.service.js";

export interface AuthTokens {
  accessToken: string;
  refreshToken: string;
  accessExpiresIn: string;
}

function publicUser(u: UserDoc) {
  return {
    id: u._id.toString(),
    email: u.email,
    name: u.name,
    phone: u.phone ?? null,
    role: u.role as UserRole,
    restaurantId: u.restaurantId?.toString() ?? null,
  };
}

function issueTokens(user: UserDoc): AuthTokens {
  const accessToken = signAccessToken({
    sub: user._id.toString(),
    role: user.role,
    ...(user.restaurantId ? { restaurantId: user.restaurantId.toString() } : {}),
  });
  const refreshToken = generateRefreshToken();
  return { accessToken, refreshToken, accessExpiresIn: env.ACCESS_TOKEN_TTL };
}

async function createSession(userId: UserDoc["_id"], refreshToken: string, userAgent?: string) {
  await Session.create({
    userId,
    refreshTokenHash: hashRefreshToken(refreshToken),
    expiresAt: new Date(Date.now() + env.REFRESH_TOKEN_TTL_DAYS * 86_400_000),
    ...(userAgent ? { userAgent } : {}),
  });
}

export async function register(input: RegisterInput, userAgent?: string) {
  const exists = await User.exists({ email: input.email });
  if (exists) throw conflict("Cet email est déjà utilisé");
  const passwordHash = await argon2.hash(input.password, { type: argon2.argon2id });
  const user = await User.create({
    email: input.email,
    passwordHash,
    name: input.name,
    ...(input.phone ? { phone: input.phone } : {}),
    // Rôle toujours imposé côté serveur : le body public ne peut pas
    // promouvoir un compte en restaurant/admin (voir partner-requests).
    role: "customer",
  });
  const tokens = issueTokens(user);
  await createSession(user._id, tokens.refreshToken, userAgent);
  return { user: publicUser(user), tokens };
}

export async function login(input: LoginInput, userAgent?: string) {
  const user = await User.findOne({ email: input.email });
  if (!user || !(await argon2.verify(user.passwordHash, input.password))) {
    throw unauthorized("Email ou mot de passe incorrect");
  }
  const tokens = issueTokens(user);
  await createSession(user._id, tokens.refreshToken, userAgent);
  return { user: publicUser(user), tokens };
}

// Rotation : le refresh token présenté est hashé, la session est marquée
// replacedBy et un nouveau couple de tokens est émis. Réutilisation d'un
// token révoqué → toute la chaîne de sessions du user est révoquée.
export async function refresh(refreshToken: string) {
  const hash = hashRefreshToken(refreshToken);
  const session = await Session.findOne({ refreshTokenHash: hash });
  if (!session) throw unauthorized("Refresh token invalide");
  if (session.revokedAt) {
    await Session.updateMany(
      { userId: session.userId, revokedAt: null },
      { $set: { revokedAt: new Date() } },
    );
    throw unauthorized("Session révoquée — reconnectez-vous");
  }
  if (session.expiresAt.getTime() < Date.now()) {
    session.revokedAt = new Date();
    await session.save();
    throw unauthorized("Session expirée — reconnectez-vous");
  }
  const user = await User.findById(session.userId);
  if (!user) throw unauthorized("Utilisateur introuvable");

  const next = generateRefreshToken();
  const nextHash = hashRefreshToken(next);
  session.replacedBy = nextHash;
  session.revokedAt = new Date();
  await session.save();
  await createSession(user._id, next);

  return {
    tokens: {
      accessToken: signAccessToken({
        sub: user._id.toString(),
        role: user.role,
        ...(user.restaurantId ? { restaurantId: user.restaurantId.toString() } : {}),
      }),
      refreshToken: next,
      accessExpiresIn: env.ACCESS_TOKEN_TTL,
    },
  };
}

export async function logout(refreshToken: string) {
  const hash = hashRefreshToken(refreshToken);
  await Session.updateOne(
    { refreshTokenHash: hash, revokedAt: null },
    { $set: { revokedAt: new Date() } },
  );
}

export async function logoutAll(userId: string) {
  await Session.updateMany(
    { userId, revokedAt: null },
    { $set: { revokedAt: new Date() } },
  );
}

// Récupère les commandes passées en invité au moment de la création du compte.
export async function claimGuestOrdersForUser(userId: string, guestTokens: string[]) {
  return claimOrders(userId, guestTokens);
}

// Middleware helpers
export function payloadFromHeader(authHeader: string | undefined): AccessTokenPayload {
  if (!authHeader?.startsWith("Bearer ")) throw unauthorized("Token manquant");
  try {
    return verifyAccessToken(authHeader.slice(7));
  } catch {
    throw unauthorized("Token invalide ou expiré");
  }
}
