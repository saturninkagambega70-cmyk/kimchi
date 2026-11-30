import { Types } from "mongoose";
import { conflict, notFound } from "../../lib/errors.js";
import { User } from "../auth/user.model.js";
import { Restaurant } from "../catalog/restaurant.model.js";
import { Zone } from "../catalog/zone.model.js";
import type { PartnerRequestInput } from "./partner.dto.js";
import { PartnerRequest } from "./partner.model.js";

/// Une demande par compte, et seulement pour un customer (contrôle dans la
/// route). Le rôle est toujours imposé côté serveur à l'approbation.
export async function submitRequest(ownerId: string, input: PartnerRequestInput) {
  const oid = new Types.ObjectId(ownerId);
  const existing = await PartnerRequest.exists({ ownerId: oid });
  if (existing) throw conflict("Une demande est déjà enregistrée pour ce compte");

  const zone = await Zone.findOne({ active: true }).sort({ id: 1 }).lean();
  if (!zone) throw notFound("Aucune zone de livraison active");

  return PartnerRequest.create({
    ...input,
    ownerId: oid,
    zoneId: zone.id,
    status: "pending",
  });
}

export async function myRequest(ownerId: string) {
  return PartnerRequest.findOne({ ownerId: new Types.ObjectId(ownerId) }).lean();
}

/// Approbation admin : crée le restaurant, promeut le compte et l'attache au
/// restaurant. Le menu reste vide : le restaurateur le remplit ensuite via le
/// CRUD `/restaurants/:id/menu` (aucun plat inventé).
export async function approveRequest(id: string) {
  const request = await PartnerRequest.findById(id);
  if (!request || request.status !== "pending") {
    throw notFound("Demande introuvable ou déjà traitée");
  }
  const owner = await User.findById(request.ownerId);
  if (!owner) throw notFound("Compte demandeur introuvable");
  if (owner.role !== "customer") throw conflict("Le compte n'est plus un client");

  const zone = await Zone.findOne({ id: request.zoneId, active: true }).lean();
  if (!zone) throw notFound("Zone de la demande introuvable");

  const restaurant = await Restaurant.create({
    name: request.restaurantName,
    zoneId: zone.id,
    address: request.orgName,
    ...(request.phone ? { phone: request.phone } : {}),
  });

  owner.role = "restaurant";
  owner.restaurantId = restaurant._id;
  await owner.save();

  request.status = "approved";
  request.reviewedAt = new Date();
  await request.save();

  return {
    restaurant: { id: restaurant._id.toString(), name: restaurant.name, zoneId: restaurant.zoneId },
    user: { id: owner._id.toString(), role: owner.role, restaurantId: restaurant._id.toString() },
  };
}
