import request from "supertest";
import { afterAll, afterEach, beforeAll, describe, expect, it } from "vitest";
import { bootstrapIntegration, resetDb } from "./integration.js";
import { PASSWORD, login, uniqueIp } from "./helpers.js";

const ctx = await bootstrapIntegration();

beforeAll(async () => {
  await ctx.mongoose.connect(ctx.uri);
});
afterEach(async () => {
  await resetDb(ctx.mongoose);
});
afterAll(async () => {
  await ctx.mongoose.disconnect();
});

describe("Flux d'authentification (DB réelle)", () => {
  it("inscrit, refuse un doublon et ne fuit pas le hash du mot de passe", async () => {
    const payload = { email: "alice@kimchi.test", password: PASSWORD, name: "Alice" };
    const res = await request(ctx.app).post("/api/v1/auth/register").set("X-Forwarded-For", uniqueIp()).send(payload);
    expect(res.status).toBe(201);
    expect(res.body.user.email).toBe(payload.email);
    expect(res.body.user.role).toBe("customer");
    expect(res.body.tokens.accessToken).toBeTruthy();
    expect(res.body.tokens.refreshToken).toBeTruthy();
    expect(JSON.stringify(res.body)).not.toContain("passwordHash");

    const dup = await request(ctx.app).post("/api/v1/auth/register").set("X-Forwarded-For", uniqueIp()).send(payload);
    expect(dup.status).toBe(409);
    expect(dup.body.error.code).toBe("conflict");

    const bad = await request(ctx.app)
      .post("/api/v1/auth/register")
      .set("X-Forwarded-For", uniqueIp())
      .send({ ...payload, email: "short", surprise: true });
    expect(bad.status).toBe(422);
    expect(bad.body.error.code).toBe("unprocessable");
    expect(Array.isArray(bad.body.error.details)).toBe(true);
  });

  it("connecte avec les bons identifiants et rejette un mauvais mot de passe", async () => {
    await request(ctx.app)
      .post("/api/v1/auth/register")
      .set("X-Forwarded-For", uniqueIp())
      .send({ email: "bob@kimchi.test", password: PASSWORD, name: "Bob" });

    const wrong = await request(ctx.app)
      .post("/api/v1/auth/login")
      .set("X-Forwarded-For", uniqueIp())
      .send({ email: "bob@kimchi.test", password: "mauvais-mot-de-passe" });
    expect(wrong.status).toBe(401);

    const ok = await request(ctx.app)
      .post("/api/v1/auth/login")
      .set("X-Forwarded-For", uniqueIp())
      .send({ email: "bob@kimchi.test", password: PASSWORD });
    expect(ok.status).toBe(200);
    expect(ok.body.user.email).toBe("bob@kimchi.test");
  });

  it("fait tourner le refresh token et révoque la chaîne en cas de réutilisation", async () => {
    await request(ctx.app)
      .post("/api/v1/auth/register")
      .set("X-Forwarded-For", uniqueIp())
      .send({ email: "carole@kimchi.test", password: PASSWORD, name: "Carole" });
    const first = await login(ctx, "carole@kimchi.test");

    // Les sessions ne stockent que le hash SHA-256 du refresh token.
    const stored = await ctx.models.Session.find({}).lean();
    // 1 session à l'inscription + 1 au login.
    expect(stored).toHaveLength(2);
    expect(stored.some((s) => s.refreshTokenHash === first.refreshToken)).toBe(false);
    expect(stored.every((s) => /^[0-9a-f]{64}$/.test(s.refreshTokenHash))).toBe(true);

    const rotated = await request(ctx.app)
      .post("/api/v1/auth/refresh")
      .set("X-Forwarded-For", uniqueIp())
      .send({ refreshToken: first.refreshToken });
    expect(rotated.status).toBe(200);
    expect(rotated.body.tokens.refreshToken).not.toBe(first.refreshToken);
    expect(rotated.body.tokens.accessToken).toBeTruthy();

    const replay = await request(ctx.app)
      .post("/api/v1/auth/refresh")
      .set("X-Forwarded-For", uniqueIp())
      .send({ refreshToken: first.refreshToken });
    expect(replay.status).toBe(401);

    // Le token issu de la rotation appartient à la même chaîne : il est révoqué.
    const chained = await request(ctx.app)
      .post("/api/v1/auth/refresh")
      .set("X-Forwarded-For", uniqueIp())
      .send({ refreshToken: rotated.body.tokens.refreshToken });
    expect(chained.status).toBe(401);
    expect(await ctx.models.Session.countDocuments({ revokedAt: null })).toBe(0);
  });

  it("déconnecte la session courante via logout", async () => {
    await request(ctx.app)
      .post("/api/v1/auth/register")
      .set("X-Forwarded-For", uniqueIp())
      .send({ email: "diane@kimchi.test", password: PASSWORD, name: "Diane" });
    const tokens = await login(ctx, "diane@kimchi.test");

    const logout = await request(ctx.app)
      .post("/api/v1/auth/logout")
      .set("X-Forwarded-For", uniqueIp())
      .send({ refreshToken: tokens.refreshToken });
    expect(logout.status).toBe(204);

    const refresh = await request(ctx.app)
      .post("/api/v1/auth/refresh")
      .set("X-Forwarded-For", uniqueIp())
      .send({ refreshToken: tokens.refreshToken });
    expect(refresh.status).toBe(401);
  });
});
