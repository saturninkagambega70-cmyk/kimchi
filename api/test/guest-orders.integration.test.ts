import request from "supertest";
import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it } from "vitest";
import { hashOrderAccessToken } from "../src/modules/auth/tokens.js";
import { bootstrapIntegration, resetDb } from "./integration.js";
import { bearer, createMenu, createRestaurant, createUser, login, uniqueIp } from "./helpers.js";

const ctx = await bootstrapIntegration();
let restaurantId: string;
let itemId: string;
let userId: string;
let customerToken: string;

beforeAll(async () => {
  await ctx.mongoose.connect(ctx.uri);
});

beforeEach(async () => {
  await resetDb(ctx.mongoose);
  const restaurant = await createRestaurant(ctx, { minOrderXof: 1000, deliveryFeeXof: 500 });
  restaurantId = restaurant._id.toString();
  const { item } = await createMenu(ctx, restaurantId, 1500);
  itemId = item._id.toString();
  const { user } = await createUser(ctx, { email: "guest-claim@kimchi.test" });
  userId = user._id.toString();
  customerToken = (await login(ctx, "guest-claim@kimchi.test")).accessToken;
});

afterEach(async () => {
  await resetDb(ctx.mongoose);
});
afterAll(async () => {
  await ctx.mongoose.disconnect();
});

// Une IP distincte par requête : le rate-limit du router invité (30/15min)
// reste actif sans rendre la suite de tests dépendante de son compteur.
function guestPayload(extra: Record<string, unknown> = {}) {
  return {
    restaurantId,
    items: [{ menuItemId: itemId, qty: 2 }],
    fulfillmentMode: "delivery",
    address: "Ouaga 2000",
    contactName: "Invité",
    contactPhone: "+226 00 00 00 00",
    paymentMethod: "cash",
    ...extra,
  };
}

function postGuest(extra: Record<string, unknown> = {}) {
  return request(ctx.app)
    .post("/api/v1/orders/guest")
    .set("X-Forwarded-For", uniqueIp())
    .send(guestPayload(extra));
}

function getGuest(id: string, token?: string) {
  const req = request(ctx.app).get(`/api/v1/orders/guest/${id}`).set("X-Forwarded-For", uniqueIp());
  if (token !== undefined) req.set("X-Guest-Token", token);
  return req;
}

function cancelGuest(id: string, token?: string, body?: Record<string, unknown>) {
  const req = request(ctx.app).post(`/api/v1/orders/guest/${id}/cancel`).set("X-Forwarded-For", uniqueIp());
  if (token !== undefined) req.set("X-Guest-Token", token);
  if (body !== undefined) req.send(body);
  return req;
}

describe("Commandes invitées & claim (DB réelle)", () => {
  it("crée une commande invitée avec des prix serveur et un token opaque (jamais le hash)", async () => {
    // Les prix envoyés par le client sont refusés par le schéma strict…
    expect((await postGuest({ totalXof: 1, unitPriceXof: 1 })).status).toBe(422);

    const res = await postGuest();
    expect(res.status).toBe(201);
    expect(res.body.data).toBeUndefined();
    const token = res.body.guestToken as string;
    expect(typeof token).toBe("string");
    expect(token.length).toBeGreaterThan(20);

    // …et les prix de la commande invitée sont recalculés depuis le menu.
    expect(res.body.order.subtotalXof).toBe(3000);
    expect(res.body.order.deliveryFeeXof).toBe(500);
    expect(res.body.order.totalXof).toBe(3500);
    expect(res.body.order.items[0].unitPriceXof).toBe(1500);
    expect(res.body.order.status).toBe("placed");
    expect(res.body.order.customerId).toBeNull();

    // Ni le token en clair ni son hash ne fuient dans la réponse.
    expect(JSON.stringify(res.body)).not.toContain("guestTokenHash");
    expect(JSON.stringify(res.body)).not.toContain(hashOrderAccessToken(token));

    const stored = await ctx.models.Order.findById(res.body.order._id).select("+guestTokenHash").lean();
    expect(stored?.customerId).toBeNull();
    expect(stored?.guestTokenHash).toBe(hashOrderAccessToken(token));
    expect(stored?.statusHistory[0]?.by).toBe("guest");
  });

  it("exige un nom et un téléphone de contact non vides", async () => {
    const { contactName: _name, contactPhone: _phone, ...withoutContact } = guestPayload();
    const res = await request(ctx.app)
      .post("/api/v1/orders/guest")
      .set("X-Forwarded-For", uniqueIp())
      .send(withoutContact);
    expect(res.status).toBe(422);
  });

  it("lit et annule avec le bon token ; 401 sans header, 404 avec un mauvais token", async () => {
    const created = await postGuest();
    const id = String(created.body.order._id);
    const token = created.body.guestToken as string;

    const read = await getGuest(id, token);
    expect(read.status).toBe(200);
    expect(read.body.data._id).toBe(id);
    expect(read.body.data).not.toHaveProperty("guestTokenHash");

    expect((await getGuest(id)).status).toBe(401);
    expect((await getGuest(id, "token-errone")).status).toBe(404);

    const cancelled = await cancelGuest(id, token, { reason: "Changement d'avis" });
    expect(cancelled.status).toBe(200);
    expect(cancelled.body.data.status).toBe("cancelled");
    expect((await getGuest(id, token)).body.data.cancelReason).toBe("Changement d'avis");

    // Placed → cancelled seulement : une seconde annulation est refusée.
    expect((await cancelGuest(id, token)).status).toBe(409);
    expect((await cancelGuest(id, "token-errone")).status).toBe(404);
  });

  it("accepte une annulation sans corps et refuse un token d'un autre invité", async () => {
    const first = await postGuest();
    const second = await postGuest();
    const id = String(first.body.order._id);

    expect((await getGuest(id, second.body.guestToken)).status).toBe(404);

    const cancelled = await cancelGuest(id, first.body.guestToken);
    expect(cancelled.status).toBe(200);
    expect(cancelled.body.data.status).toBe("cancelled");
  });

  it("récupère les commandes invitées au claim ; le token ne marche plus ensuite", async () => {
    const created = await postGuest();
    const id = String(created.body.order._id);
    const token = created.body.guestToken as string;

    const claim = await request(ctx.app)
      .post("/api/v1/auth/claim")
      .set("X-Forwarded-For", uniqueIp())
      .set(bearer(customerToken))
      .send({ guestTokens: [token, "token-inconnu"] });
    expect(claim.status).toBe(200);
    expect(claim.body).toEqual({ claimed: 1 });

    const list = await request(ctx.app).get("/api/v1/orders").set(bearer(customerToken));
    expect(list.status).toBe(200);
    expect(list.body.data.map((o: { _id: string }) => o._id)).toContain(id);

    const stored = await ctx.models.Order.findById(id).select("+guestTokenHash").lean();
    expect(stored?.customerId?.toString()).toBe(userId);
    expect(stored?.guestTokenHash).toBeUndefined();

    // Le token consommé n'autorise plus ni lecture ni annulation.
    expect((await getGuest(id, token)).status).toBe(404);
    expect((await cancelGuest(id, token)).status).toBe(404);

    // Les invalides sont ignorés silencieusement.
    const again = await request(ctx.app)
      .post("/api/v1/auth/claim")
      .set("X-Forwarded-For", uniqueIp())
      .set(bearer(customerToken))
      .send({ guestTokens: [token] });
    expect(again.status).toBe(200);
    expect(again.body).toEqual({ claimed: 0 });
  });

  it("protège le claim (Bearer + body strict) et n'ouvre pas les commandes d'autrui aux invités", async () => {
    expect((await request(ctx.app).post("/api/v1/auth/claim").send({ guestTokens: ["x"] })).status).toBe(401);
    const badBody = await request(ctx.app)
      .post("/api/v1/auth/claim")
      .set(bearer(customerToken))
      .send({ guestTokens: [] });
    expect(badBody.status).toBe(422);

    const userOrder = await request(ctx.app)
      .post("/api/v1/orders")
      .set(bearer(customerToken))
      .send(guestPayload());
    expect(userOrder.status).toBe(201);

    const guest = await postGuest();
    const guestToken = guest.body.guestToken as string;

    // Le jeton invité ne donne accès ni à la commande d'un user connecté…
    expect((await getGuest(String(userOrder.body.data._id), guestToken)).status).toBe(404);
    // …ni aux routes authentifiées (le router principal garde requireAuth).
    const authRoute = await request(ctx.app)
      .get(`/api/v1/orders/${userOrder.body.data._id}`)
      .set("X-Guest-Token", guestToken);
    expect(authRoute.status).toBe(401);
    expect((await getGuest(String(guest.body.order._id), guestToken)).status).toBe(200);
  });
});
