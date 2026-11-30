import request from "supertest";
import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it } from "vitest";
import { bootstrapIntegration, resetDb } from "./integration.js";
import { PASSWORD, bearer, createUser, login, uniqueIp } from "./helpers.js";

const ctx = await bootstrapIntegration();

beforeAll(async () => {
  await ctx.mongoose.connect(ctx.uri);
});
beforeEach(async () => {
  await ctx.models.Zone.create({
    id: "ouaga-2000",
    name: "Ouaga 2000",
    centerLat: 12.3651,
    centerLng: -1.5419,
    radiusKm: 5,
    active: true,
  });
});
afterEach(async () => {
  await resetDb(ctx.mongoose);
});
afterAll(async () => {
  await ctx.mongoose.disconnect();
});

const payload = {
  orgName: "Kagambega SARL",
  restaurantName: "Le Nouveau Baobab",
  adminName: "Saturnin Kagambega",
  email: "resto-nouveau@kimchi.test",
  phone: "+22670123456",
};

describe("Devenir restaurateur (DB réelle)", () => {
  it("refuse une auto-promotion au rôle restaurant/admin à l'inscription", async () => {
    for (const role of ["restaurant", "admin"]) {
      const res = await request(ctx.app)
        .post("/api/v1/auth/register")
        .set("X-Forwarded-For", uniqueIp())
        .send({ email: `escalade-${role}@kimchi.test`, password: PASSWORD, name: "Escalade", role });
      expect(res.status).toBe(422);
      expect(res.body.error.code).toBe("unprocessable");
    }
  });

  it("soumet une demande, la liste admin la voit et l'approbation promeut le compte", async () => {
    const registered = await request(ctx.app)
      .post("/api/v1/auth/register")
      .set("X-Forwarded-For", uniqueIp())
      .send({ email: "porteur@kimchi.test", password: PASSWORD, name: "Porteur" });
    expect(registered.status).toBe(201);
    expect(registered.body.user.role).toBe("customer");
    const customer = await login(ctx, "porteur@kimchi.test");

    const submitted = await request(ctx.app)
      .post("/api/v1/partner/requests")
      .set(bearer(customer.accessToken))
      .send(payload);
    expect(submitted.status).toBe(201);
    expect(submitted.body.data.status).toBe("pending");

    const duplicate = await request(ctx.app)
      .post("/api/v1/partner/requests")
      .set(bearer(customer.accessToken))
      .send(payload);
    expect(duplicate.status).toBe(409);

    const mine = await request(ctx.app)
      .get("/api/v1/partner/requests/mine")
      .set(bearer(customer.accessToken));
    expect(mine.status).toBe(200);
    expect(mine.body.data.restaurantName).toBe(payload.restaurantName);

    await createUser(ctx, { email: "superviseur@kimchi.test", role: "admin" });
    const admin = await login(ctx, "superviseur@kimchi.test");

    const forbidden = await request(ctx.app)
      .get("/api/v1/admin/partner-requests")
      .set(bearer(customer.accessToken));
    expect(forbidden.status).toBe(403);

    const list = await request(ctx.app)
      .get("/api/v1/admin/partner-requests")
      .set(bearer(admin.accessToken));
    expect(list.status).toBe(200);
    expect(list.body.meta.total).toBe(1);
    const requestId = list.body.data[0]._id as string;

    const approved = await request(ctx.app)
      .post(`/api/v1/admin/partner-requests/${requestId}/approve`)
      .set(bearer(admin.accessToken));
    expect(approved.status).toBe(200);
    expect(approved.body.data.user.role).toBe("restaurant");
    expect(approved.body.data.restaurant.name).toBe(payload.restaurantName);

    // Le token émis avant l'approbation reste customer : il faut se reconnecter
    // pour obtenir le rôle restaurant dans le JWT.
    const promoted = await login(ctx, "porteur@kimchi.test");
    const own = await request(ctx.app)
      .patch(`/api/v1/restaurants/${approved.body.data.restaurant.id}`)
      .set(bearer(promoted.accessToken))
      .send({ minOrderXof: 1500 });
    expect(own.status).toBe(200);
    expect(own.body.data.minOrderXof).toBe(1500);
  });
});
