import request from "supertest";
import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it } from "vitest";
import { bootstrapIntegration, resetDb } from "./integration.js";
import { bearer, createRestaurant, createUser, login } from "./helpers.js";

const ctx = await bootstrapIntegration();
let restaurantId: string;
let token: string;

beforeAll(async () => {
  await ctx.mongoose.connect(ctx.uri);
});

beforeEach(async () => {
  await resetDb(ctx.mongoose);
  const restaurant = await createRestaurant(ctx, { name: "Menu test" });
  restaurantId = restaurant._id.toString();
  await createUser(ctx, { email: "menu-owner@kimchi.test", role: "restaurant", restaurantId });
  token = (await login(ctx, "menu-owner@kimchi.test")).accessToken;
});

afterEach(async () => {
  await resetDb(ctx.mongoose);
});
afterAll(async () => {
  await ctx.mongoose.disconnect();
});

const auth = () => bearer(token);
const base = () => `/api/v1/restaurants/${restaurantId}/menu`;

describe("CRUD menu du propriétaire", () => {
  it("crée une catégorie, un plat à prix XOF entier, modifie puis désactive", async () => {
    const category = await request(ctx.app)
      .post(`${base()}/categories`)
      .set(auth())
      .send({ name: "Plats du jour", sortOrder: 2 });
    expect(category.status).toBe(201);
    const categoryId = String(category.body.data._id);

    const created = await request(ctx.app)
      .post(`${base()}/items`)
      .set(auth())
      .send({ categoryId, name: "Attiéké poisson", priceXof: 2500, ingredients: ["poisson", "attiéké"] });
    expect(created.status).toBe(201);
    const itemId = String(created.body.data._id);
    expect(created.body.data.priceXof).toBe(2500);

    const patched = await request(ctx.app)
      .patch(`${base()}/items/${itemId}`)
      .set(auth())
      .send({ priceXof: 3000, available: false });
    expect(patched.status).toBe(200);
    expect(patched.body.data.priceXof).toBe(3000);
    expect(patched.body.data.available).toBe(false);

    const list = await request(ctx.app).get(`${base()}/items`).set(auth());
    expect(list.body.data).toHaveLength(1);
    expect(list.body.data[0].available).toBe(false);

    const publicView = await request(ctx.app).get(`/api/v1/restaurants/${restaurantId}`);
    expect(publicView.status).toBe(200);
    expect(publicView.body.data.menu.categories).toHaveLength(1);
    expect(publicView.body.data.menu.items).toHaveLength(0);

    const removed = await request(ctx.app).delete(`${base()}/items/${itemId}?permanent=true`).set(auth());
    expect(removed.status).toBe(200);
    expect(removed.body.data.deleted).toBe(true);
    expect(await ctx.models.MenuItem.countDocuments()).toBe(0);
  });

  it("refuse un prix XOF non entier, un champ inconnu et une catégorie d'autrui", async () => {
    const cat = await request(ctx.app).post(`${base()}/categories`).set(auth()).send({ name: "Catégorie" });
    expect(cat.status).toBe(201);
    const categoryId = String(cat.body.data._id);
    const badPrice = await request(ctx.app)
      .post(`${base()}/items`)
      .set(auth())
      .send({ categoryId, name: "Plat", priceXof: 12.5 });
    expect(badPrice.status).toBe(422);
    expect(badPrice.body.error.code).toBe("unprocessable");

    const unknownField = await request(ctx.app)
      .post(`${base()}/categories`)
      .set(auth())
      .send({ name: "Catégorie", prix: 500 });
    expect(unknownField.status).toBe(422);

    const other = await createRestaurant(ctx, { name: "Autre resto" });
    const foreign = await request(ctx.app)
      .post(`${base()}/items`)
      .set(auth())
      .send({ categoryId: other._id.toString(), name: "Intrus", priceXof: 1000 });
    expect(foreign.status).toBe(404);
  });

  it("désactive une catégorie avec ses plats, puis la supprime si elle est vide", async () => {
    const category = await request(ctx.app).post(`${base()}/categories`).set(auth()).send({ name: "Anciens plats" });
    const categoryId = String(category.body.data._id);
    await request(ctx.app)
      .post(`${base()}/items`)
      .set(auth())
      .send({ categoryId, name: "Ancien plat", priceXof: 1500 });

    const fullDelete = await request(ctx.app).delete(`${base()}/categories/${categoryId}?permanent=true`).set(auth());
    expect(fullDelete.status).toBe(409);

    const deactivate = await request(ctx.app).delete(`${base()}/categories/${categoryId}`).set(auth());
    expect(deactivate.status).toBe(200);
    expect(deactivate.body.data.active).toBe(false);
    expect(deactivate.body.data.itemsDeactivated).toBe(1);

    const publicView = await request(ctx.app).get(`/api/v1/restaurants/${restaurantId}`);
    expect(publicView.body.data.menu.categories).toHaveLength(0);

    const reactivate = await request(ctx.app).patch(`${base()}/categories/${categoryId}`).set(auth()).send({ active: true });
    expect(reactivate.status).toBe(200);
    const item = await ctx.models.MenuItem.findOne({ restaurantId }).lean();
    await request(ctx.app).delete(`${base()}/items/${item?._id}?permanent=true`).set(auth());
    const nowEmpty = await request(ctx.app).delete(`${base()}/categories/${categoryId}?permanent=true`).set(auth());
    expect(nowEmpty.status).toBe(200);
    expect(nowEmpty.body.data.deleted).toBe(true);
  });
});
