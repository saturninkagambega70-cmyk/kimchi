import request from "supertest";
import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it } from "vitest";
import { bootstrapIntegration, resetDb, type IntegrationContext } from "./integration.js";
import { bearer, createMenu, createRestaurant, createUser, login } from "./helpers.js";

const ctx = await bootstrapIntegration();
let restA: string;
let restB: string;
let tokens: Record<string, { accessToken: string; refreshToken: string }>;

beforeAll(async () => {
  await ctx.mongoose.connect(ctx.uri);
});

beforeEach(async () => {
  await resetDb(ctx.mongoose);
  const restaurantA = await createRestaurant(ctx, { name: "Chez A" });
  const restaurantB = await createRestaurant(ctx, { name: "Chez B" });
  restA = restaurantA._id.toString();
  restB = restaurantB._id.toString();

  await createUser(ctx, { email: "client-a@kimchi.test" });
  await createUser(ctx, { email: "client-b@kimchi.test" });
  await createUser(ctx, { email: "owner-a@kimchi.test", role: "restaurant", restaurantId: restA });
  await createUser(ctx, { email: "owner-b@kimchi.test", role: "restaurant", restaurantId: restB });
  await createUser(ctx, { email: "admin@kimchi.test", role: "admin" });

  tokens = {
    a: await login(ctx, "client-a@kimchi.test"),
    b: await login(ctx, "client-b@kimchi.test"),
    ownerA: await login(ctx, "owner-a@kimchi.test"),
    ownerB: await login(ctx, "owner-b@kimchi.test"),
    admin: await login(ctx, "admin@kimchi.test"),
  };

  const { item } = await createMenu(ctx, restA, 1500);
  await ctx.models.Order.create({
    orderNumber: "KH-TEST-0001",
    customerId: (await ctx.models.User.findOne({ email: "client-a@kimchi.test" }))._id,
    restaurantId: restaurantA._id,
    items: [{ menuItemId: item._id, name: item.name, qty: 1, unitPriceXof: 1500 }],
    status: "placed",
    fulfillmentMode: "pickup",
    subtotalXof: 1500,
    deliveryFeeXof: 0,
    totalXof: 1500,
    paymentMethod: "cash",
    statusHistory: [{ status: "placed", by: "seed" }],
  });
  const userA = await ctx.models.User.findOne({ email: "client-a@kimchi.test" });
  await ctx.models.Address.create({ userId: userA._id, line: "Adresse de A", zoneId: "ouaga-2000" });
  await ctx.models.Favorite.create({ userId: userA._id, restaurantId: restaurantA._id });
});

afterEach(async () => {
  await resetDb(ctx.mongoose);
});
afterAll(async () => {
  await ctx.mongoose.disconnect();
});

async function idOf(model: IntegrationContext["models"]["Order"], orderNumber = "KH-TEST-0001") {
  const doc = await model.findOne({ orderNumber }).lean();
  return String(doc?._id);
}

describe("Autorisation anti-fuite : le client B ne voit ni ne touche A", () => {
  it("ne lit pas la commande de A et ne voit qu ses propres commandes", async () => {
    const orderId = await idOf(ctx.models.Order);
    const read = await request(ctx.app).get(`/api/v1/orders/${orderId}`).set(bearer(tokens.b.accessToken));
    expect(read.status).toBe(404);
    expect(read.body.error.code).toBe("not_found");

    const listB = await request(ctx.app).get("/api/v1/orders").set(bearer(tokens.b.accessToken));
    expect(listB.status).toBe(200);
    expect(listB.body.data).toHaveLength(0);

    const listA = await request(ctx.app).get("/api/v1/orders").set(bearer(tokens.a.accessToken));
    expect(listA.body.data).toHaveLength(1);

    const cancel = await request(ctx.app).post(`/api/v1/orders/${orderId}/cancel`).set(bearer(tokens.b.accessToken)).send({});
    expect(cancel.status).toBe(404);
  });

  it("ne supprime ni l'adresse ni le favori de A", async () => {
    const address = await ctx.models.Address.findOne({ line: "Adresse de A" }).lean();
    const delAddress = await request(ctx.app)
      .delete(`/api/v1/addresses/${address?._id}`)
      .set(bearer(tokens.b.accessToken));
    expect(delAddress.status).toBe(404);

    const favorite = await ctx.models.Favorite.findOne({}).lean();
    const delFavorite = await request(ctx.app)
      .delete(`/api/v1/favorites/restaurant/${favorite?.restaurantId}`)
      .set(bearer(tokens.b.accessToken));
    expect(delFavorite.status).toBe(404);

    expect(await ctx.models.Address.countDocuments()).toBe(1);
    expect(await ctx.models.Favorite.countDocuments()).toBe(1);
    const listB = await request(ctx.app).get("/api/v1/favorites").set(bearer(tokens.b.accessToken));
    expect(listB.body.data).toHaveLength(0);
  });

  it("un restaurateur ne lit pas les commandes de l'autre restaurant", async () => {
    const orderId = await idOf(ctx.models.Order);
    const read = await request(ctx.app).get(`/api/v1/orders/${orderId}`).set(bearer(tokens.ownerB.accessToken));
    expect(read.status).toBe(404);
    const own = await request(ctx.app).get(`/api/v1/orders/${orderId}`).set(bearer(tokens.ownerA.accessToken));
    expect(own.status).toBe(200);
  });
});

describe("Autorisation anti-fuite : restaurant et menu", () => {
  it("refuse à un restaurateur le restaurant d'un autre (404) et donne 403 à un client", async () => {
    const patch = await request(ctx.app)
      .patch(`/api/v1/restaurants/${restA}`)
      .set(bearer(tokens.ownerB.accessToken))
      .send({ acceptingOrders: false });
    expect(patch.status).toBe(404);

    const customer = await request(ctx.app)
      .patch(`/api/v1/restaurants/${restA}`)
      .set(bearer(tokens.b.accessToken))
      .send({ acceptingOrders: false });
    expect(customer.status).toBe(403);

    const owner = await request(ctx.app)
      .patch(`/api/v1/restaurants/${restA}`)
      .set(bearer(tokens.ownerA.accessToken))
      .send({ acceptingOrders: false, minOrderXof: 2500 });
    expect(owner.status).toBe(200);
    expect(owner.body.data.acceptingOrders).toBe(false);
    expect(owner.body.data.minOrderXof).toBe(2500);
  });

  it("refuse tout CRUD menu sur le restaurant d'autrui (404)", async () => {
    const category = await ctx.models.MenuCategory.findOne({ restaurantId: restA }).lean();
    const item = await ctx.models.MenuItem.findOne({ restaurantId: restA }).lean();
    const h = bearer(tokens.ownerB.accessToken);

    const list = await request(ctx.app).get(`/api/v1/restaurants/${restA}/menu/categories`).set(h);
    expect(list.status).toBe(404);
    const create = await request(ctx.app).post(`/api/v1/restaurants/${restA}/menu/categories`).set(h).send({ name: "Intrus" });
    expect(create.status).toBe(404);
    const edit = await request(ctx.app)
      .patch(`/api/v1/restaurants/${restA}/menu/categories/${category?._id}`)
      .set(h)
      .send({ name: "Intrus" });
    expect(edit.status).toBe(404);
    const del = await request(ctx.app).delete(`/api/v1/restaurants/${restA}/menu/items/${item?._id}`).set(h);
    expect(del.status).toBe(404);
    expect(await ctx.models.MenuCategory.countDocuments()).toBe(1);
    expect(await ctx.models.MenuItem.countDocuments()).toBe(1);
  });

  it("l'admin conserve l'accès à tous les restaurants et à leur menu", async () => {
    const patch = await request(ctx.app)
      .patch(`/api/v1/restaurants/${restA}`)
      .set(bearer(tokens.admin.accessToken))
      .send({ name: "Chez A (admin)" });
    expect(patch.status).toBe(200);
    const categories = await request(ctx.app)
      .get(`/api/v1/restaurants/${restA}/menu/categories`)
      .set(bearer(tokens.admin.accessToken));
    expect(categories.status).toBe(200);
    expect(categories.body.data).toHaveLength(1);
  });

  it("refuse la modification d'un plat appartenant à un autre restaurant", async () => {
    const { item } = await createMenu(ctx, restB, 2000);
    const res = await request(ctx.app)
      .patch(`/api/v1/restaurants/${restA}/menu/items/${item._id}`)
      .set(bearer(tokens.ownerA.accessToken))
      .send({ priceXof: 100 });
    expect(res.status).toBe(404);
  });
});
