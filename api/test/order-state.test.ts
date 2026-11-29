import { describe, expect, it } from "vitest";
import { ORDER_STATUSES, canTransition, type OrderStatus } from "../src/modules/orders/order.model.js";

type Actor = "customer" | "restaurant" | "admin";

const allowed: Array<[OrderStatus, OrderStatus, Actor]> = [
  ["placed", "accepted", "restaurant"],
  ["placed", "accepted", "admin"],
  ["placed", "cancelled", "customer"],
  ["placed", "cancelled", "restaurant"],
  ["placed", "cancelled", "admin"],
  ["accepted", "preparing", "restaurant"],
  ["accepted", "preparing", "admin"],
  ["accepted", "cancelled", "restaurant"],
  ["accepted", "cancelled", "admin"],
  ["preparing", "ready", "restaurant"],
  ["preparing", "ready", "admin"],
  ["preparing", "cancelled", "restaurant"],
  ["preparing", "cancelled", "admin"],
  ["ready", "picked_up", "restaurant"],
  ["ready", "picked_up", "admin"],
  ["ready", "cancelled", "admin"],
  ["picked_up", "delivered", "restaurant"],
  ["picked_up", "delivered", "admin"],
];

describe("canTransition — machine à états pure", () => {
  it("autorise exactement les transitions métier", () => {
    for (const [from, to, actor] of allowed) {
      expect(canTransition(from, to, actor)).toBe(true);
    }
  });

  it("refuse toute autre paire (self, retour en arrière, saut d'étape, terminal)", () => {
    const allowedKeys = new Set(allowed.map(([from, to, actor]) => `${from}>${to}>${actor}`));
    for (const from of ORDER_STATUSES) {
      for (const to of ORDER_STATUSES) {
        for (const actor of ["customer", "restaurant", "admin"] as const) {
          if (!allowedKeys.has(`${from}>${to}>${actor}`)) {
            expect(canTransition(from, to, actor)).toBe(false);
          }
        }
      }
    }
    expect(canTransition("placed", "delivered", "admin")).toBe(false);
    expect(canTransition("delivered", "cancelled", "admin")).toBe(false);
    expect(canTransition("cancelled", "placed", "customer")).toBe(false);
    expect(canTransition("ready", "cancelled", "customer")).toBe(false);
  });
});
