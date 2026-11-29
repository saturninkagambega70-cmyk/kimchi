import type { AccessTokenPayload } from "../auth/tokens.js";
import { notFound } from "../../lib/errors.js";

// Un restaurateur ne touche QUE son restaurant. On répond 404 (pas 403) pour
// ne pas révéler l'existence d'un restaurant appartenant à autrui (BR anti-fuite).
// L'admin conserve l'accès à toutes les ressources.
export function assertRestaurantAccess(auth: AccessTokenPayload, restaurantId: string): void {
  if (auth.role === "admin") return;
  if (auth.role !== "restaurant" || !auth.restaurantId || auth.restaurantId !== restaurantId) {
    throw notFound("Restaurant introuvable");
  }
}
