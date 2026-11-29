import argon2 from "argon2";
import request from "supertest";
import { expect } from "vitest";
import type { IntegrationContext } from "./integration.js";

export const PASSWORD = "Password123!";

// Chaque requête auth vient d'une IP différente : le rate-limit de /auth/*
// reste actif en production mais ne rend pas les tests flaky.
let ipSeq = 1;
export function uniqueIp(): string {
  const n = ipSeq++;
  return `10.0.${Math.floor(n / 250)}.${(n % 250) + 1}`;
}

export async function createUser(
  ctx: IntegrationContext,
  options: {
    email: string;
    name?: string;
    role?: "customer" | "restaurant" | "admin";
    restaurantId?: string;
    password?: string;
  },
) {
  const password = options.password ?? PASSWORD;
  const passwordHash = await argon2.hash(password, { type: argon2.argon2id });
  const user = await ctx.models.User.create({
    email: options.email,
    name: options.name ?? options.email.split("@")[0] ?? "Test",
    passwordHash,
    role: options.role ?? "customer",
    ...(options.restaurantId ? { restaurantId: options.restaurantId } : {}),
  });
  return { user, password };
}

export async function login(ctx: IntegrationContext, email: string, password = PASSWORD) {
  const res = await request(ctx.app)
    .post("/api/v1/auth/login")
    .set("X-Forwarded-For", uniqueIp())
    .send({ email, password });
  expect(res.status).toBe(200);
  return res.body.tokens as { accessToken: string; refreshToken: string; accessExpiresIn: string };
}

export function bearer(token: string) {
  return { Authorization: `Bearer ${token}` };
}

export async function createRestaurant(
  ctx: IntegrationContext,
  overrides: Record<string, unknown> = {},
) {
  return ctx.models.Restaurant.create({
    name: "Restaurant test",
    zoneId: "ouaga-2000",
    address: "Ouagadougou",
    minOrderXof: 1000,
    deliveryFeeXof: 500,
    openHourMinutes: 0,
    closeHourMinutes: 1440,
    acceptingOrders: true,
    ...overrides,
  });
}

export async function createMenu(ctx: IntegrationContext, restaurantId: string, priceXof = 1500) {
  const category = await ctx.models.MenuCategory.create({
    restaurantId,
    name: "Plats",
    sortOrder: 0,
  });
  const item = await ctx.models.MenuItem.create({
    restaurantId,
    categoryId: category._id,
    name: "Riz gras",
    priceXof,
    available: true,
  });
  return { category, item };
}
