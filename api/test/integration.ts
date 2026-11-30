import type { Express } from "express";
import type mongoose from "mongoose";
import { inject } from "vitest";

declare module "vitest" {
  interface ProvidedContext {
    mongoUri: string;
  }
}

export interface IntegrationContext {
  uri: string;
  mongoose: typeof mongoose;
  app: Express;
  models: {
    User: typeof import("../src/modules/auth/user.model.js").User;
    Session: typeof import("../src/modules/auth/user.model.js").Session;
    Restaurant: typeof import("../src/modules/catalog/restaurant.model.js").Restaurant;
    MenuCategory: typeof import("../src/modules/catalog/menu.model.js").MenuCategory;
    MenuItem: typeof import("../src/modules/catalog/menu.model.js").MenuItem;
    Order: typeof import("../src/modules/orders/order.model.js").Order;
    Favorite: typeof import("../src/modules/social/favorite.model.js").Favorite;
    Address: typeof import("../src/modules/social/address.model.js").Address;
    Zone: typeof import("../src/modules/catalog/zone.model.js").Zone;
    PartnerRequest: typeof import("../src/modules/partner/partner.model.js").PartnerRequest;
  };
}

// IMPORTANT : process.env.MONGO_URI doit être posé AVANT le premier import de
// src/config/env.ts. D'où les imports dynamiques : app et modèles lisent l'URI
// de l'instance mongodb-memory-server démarrée par global-setup.ts.
export async function bootstrapIntegration(): Promise<IntegrationContext> {
  const uri = inject<string>("mongoUri");
  process.env.MONGO_URI = uri;

  const mongooseModule = await import("mongoose");
  const { createApp } = await import("../src/app.js");
  const { User, Session } = await import("../src/modules/auth/user.model.js");
  const { Restaurant } = await import("../src/modules/catalog/restaurant.model.js");
  const { MenuCategory, MenuItem } = await import("../src/modules/catalog/menu.model.js");
  const { Order } = await import("../src/modules/orders/order.model.js");
  const { Favorite } = await import("../src/modules/social/favorite.model.js");
  const { Address } = await import("../src/modules/social/address.model.js");
  const { Zone } = await import("../src/modules/catalog/zone.model.js");
  const { PartnerRequest } = await import("../src/modules/partner/partner.model.js");

  return {
    uri,
    mongoose: mongooseModule.default,
    app: createApp(),
    models: { User, Session, Restaurant, MenuCategory, MenuItem, Order, Favorite, Address, Zone, PartnerRequest },
  };
}

export async function resetDb(db: typeof mongoose): Promise<void> {
  const collections = db.connection.collections;
  await Promise.all(Object.values(collections).map((collection) => collection.deleteMany({})));
}
