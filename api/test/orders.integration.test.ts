import request from "supertest";
import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it } from "vitest";
import { bootstrapIntegration, resetDb } from "./integration.js";
import { bearer, createMenu, createRestaurant, createUser, login } from "./helpers.js";

const ctx = await bootstrapIntegration();
let restaurantId: string;
let itemId: string;
let customerToken: string;
let ownerToken: string;
let adminToken: string;

beforeAll(async () => {
  await ctx.mongoose.connect(ctx.uri);
});

beforeEach(async () => {
  await resetDb(ctx.mongoose);
  const restaurant = await createRestaurant(ctx, { minOrderXof: 1000, deliveryFeeXof: 500 });
  restaurantId = restaurant._id.toString();
  const { item } = await createMenu(ctx, restaurantId, 1500);
  itemId = item._id.toString();
  await createUser(ctx, { email: "order-client@kimchi.test" });
  await createUser(ctx, { email: "order-owner@kimchi.test", role: "restaurant", restaurantId });
  await createUser(ctx, { email: "order-admin@kimchi.test", role: "admin" });
  customerToken = (await login(ctx, "order-client@kimchi.test")).accessToken;
  ownerToken = (await login(ctx, "order-owner@kimchi.test")).accessToken;
  adminToken = (await login(ctx, "order-admin@kimchi.test")).accessToken;
});

afterEach(async () => {
  await resetDb(ctx.mongoose);
});
afterAll(async () => {
  await ctx.mongoose.disconnect();
});

async function placeOrder(extra: Record<string, unknown> = {}) {
  const res = await request(ctx.app)
    .post("/api/v1/orders")
    .set(bearer(customerToken))
    .send({
      restaurantId,
      items: [{ menuItemId: itemId, qty: 2 }],
      fulfillmentMode: "delivery",
      address: "Ouaga 2000",
      contactName: "Client",
      contactPhone: "+226 00 00 00 00",
      paymentMethod: "cash",
      ...extra,
    });
  return res;
}

describe("Commandes (DB réelle)", () => {
  it("recalcule les prix côté serveur et rejette les champs non autorisés", async () => {
    const res = await placeOrder({ totalXof: 1, unitPriceXof: 1 });
    expect(res.status).toBe(422);
    const ok = await placeOrder();
    expect(ok.status).toBe(201);
    expect(ok.body.data.subtotalXof).toBe(3000);
    expect(ok.body.data.deliveryFeeXof).toBe(500);
    expect(ok.body.data.totalXof).toBe(3500);
    expect(ok.body.data.status).toBe("placed");
    expect(ok.body.data.items[0].unitPriceXof).toBe(1500);
  });

  it("refuse une transition invalide sans modifier le statut ni l'historique", async () => {
    const order = await placeOrder();
    const orderId = String(order.body.data._id);

    const invalid = await request(ctx.app)
      .patch(`/api/v1/orders/${orderId}/status`)
      .set(bearer(ownerToken))
      .send({ status: "delivered" });
    expect(invalid.status).toBe(409);
    expect(invalid.body.error.code).toBe("conflict");

    const stored = await ctx.models.Order.findById(orderId).lean();
    expect(stored?.status).toBe("placed");
    expect(stored?.statusHistory).toHaveLength(1);

    const valid = await request(ctx.app)
      .patch(`/api/v1/orders/${orderId}/status`)
      .set(bearer(ownerToken))
      .send({ status: "accepted" });
    expect(valid.status).toBe(200);
    expect(valid.body.data.status).toBe("accepted");

    const back = await request(ctx.app)
      .patch(`/api/v1/orders/${orderId}/status`)
      .set(bearer(ownerToken))
      .send({ status: "placed" });
    expect(back.status).toBe(409);

    const adminCancel = await request(ctx.app)
      .patch(`/api/v1/orders/${orderId}/status`)
      .set(bearer(adminToken))
      .send({ status: "cancelled" });
    expect(adminCancel.status).toBe(200);
  });

  it("refuse à un client l'avancement de statut (403)", async () => {
    const order = await placeOrder();
    const res = await request(ctx.app)
      .patch(`/api/v1/orders/${order.body.data._id}/status`)
      .set(bearer(customerToken))
      .send({ status: "accepted" });
    expect(res.status).toBe(403);
  });

  it("annule une commande placed par son auteur", async () => {
    const order = await placeOrder();
    const res = await request(ctx.app)
      .post(`/api/v1/orders/${order.body.data._id}/cancel`)
      .set(bearer(customerToken))
      .send({ reason: "Changement d'avis" });
    expect(res.status).toBe(200);
    expect(res.body.data.status).toBe("cancelled");
  });
});
