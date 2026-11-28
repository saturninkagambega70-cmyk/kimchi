import { describe, expect, it } from "vitest";
import request from "supertest";
import { createApp } from "../src/app.js";

// NB : createApp() n'appelle pas connectDb — /health répond sans Mongo.
const app = createApp();

describe("GET /health", () => {
  it("répond 200 avec le statut du service", async () => {
    const res = await request(app).get("/health");
    expect(res.status).toBe(200);
    expect(res.body.status).toBe("ok");
    expect(res.body.service).toBe("kimchi-api");
    expect(res.body.db).toBe("disconnected");
  });
});

describe("404", () => {
  it("renvoie le format d'erreur uniforme", async () => {
    const res = await request(app).get("/route-inexistante");
    expect(res.status).toBe(404);
    expect(res.body.error.code).toBe("not_found");
  });
});
