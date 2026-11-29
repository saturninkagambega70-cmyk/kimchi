import { Types } from "mongoose";
import { z } from "zod";
import { conflict, notFound, unprocessable } from "../../lib/errors.js";
import { MenuCategory, MenuItem } from "./menu.model.js";
import type {
  createCategorySchema,
  createItemSchema,
  updateCategorySchema,
  updateItemSchema,
} from "./menu.dto.js";

type CreateCategoryInput = z.infer<typeof createCategorySchema>;
type UpdateCategoryInput = z.infer<typeof updateCategorySchema>;
type CreateItemInput = z.infer<typeof createItemSchema>;
type UpdateItemInput = z.infer<typeof updateItemSchema>;

const oid = (id: string) => new Types.ObjectId(id);

async function findOwnedCategory(restaurantId: string, categoryId: string) {
  const category = await MenuCategory.findOne({
    _id: oid(categoryId),
    restaurantId: oid(restaurantId),
  }).lean();
  if (!category) throw notFound("Catégorie introuvable");
  return category;
}

async function findOwnedItem(restaurantId: string, itemId: string) {
  const item = await MenuItem.findOne({
    _id: oid(itemId),
    restaurantId: oid(restaurantId),
  }).lean();
  if (!item) throw notFound("Plat introuvable");
  return item;
}

export function listCategories(restaurantId: string) {
  return MenuCategory.find({ restaurantId: oid(restaurantId) })
    .sort({ sortOrder: 1, name: 1 })
    .lean();
}

export async function createCategory(restaurantId: string, input: CreateCategoryInput) {
  const category = await MenuCategory.create({
    restaurantId: oid(restaurantId),
    name: input.name,
    ...(input.sortOrder !== undefined ? { sortOrder: input.sortOrder } : {}),
  });
  return category.toObject();
}

export async function updateCategory(restaurantId: string, categoryId: string, input: UpdateCategoryInput) {
  await findOwnedCategory(restaurantId, categoryId);
  const set: Record<string, unknown> = {};
  if (input.name !== undefined) set.name = input.name;
  if (input.sortOrder !== undefined) set.sortOrder = input.sortOrder;
  if (input.active !== undefined) set.active = input.active;
  const updated = await MenuCategory.findOneAndUpdate(
    { _id: oid(categoryId), restaurantId: oid(restaurantId) },
    { $set: set },
    { new: true },
  ).lean();
  if (!updated) throw notFound("Catégorie introuvable");
  return updated;
}

// DELETE = désactivation douce par défaut (le plat reste dans l'historique des
// commandes). permanent=true supprime réellement une catégorie vide.
export async function deleteCategory(restaurantId: string, categoryId: string, permanent: boolean) {
  const category = await findOwnedCategory(restaurantId, categoryId);
  if (!permanent) {
    const result = await MenuItem.updateMany(
      { restaurantId: oid(restaurantId), categoryId: oid(categoryId) },
      { $set: { available: false } },
    );
    await MenuCategory.updateOne({ _id: category._id }, { $set: { active: false } });
    return { id: category._id.toString(), active: false, itemsDeactivated: result.modifiedCount };
  }
  const count = await MenuItem.countDocuments({ restaurantId: oid(restaurantId), categoryId: oid(categoryId) });
  if (count > 0) throw conflict("Catégorie non vide : désactivez-la ou supprimez ses plats");
  await MenuCategory.deleteOne({ _id: category._id });
  return { id: category._id.toString(), deleted: true };
}

export function listItems(restaurantId: string, categoryId?: string) {
  const filter: Record<string, unknown> = { restaurantId: oid(restaurantId) };
  if (categoryId !== undefined) filter.categoryId = oid(categoryId);
  return MenuItem.find(filter).sort({ categoryId: 1, name: 1 }).lean();
}

export async function createItem(restaurantId: string, input: CreateItemInput) {
  const category = await findOwnedCategory(restaurantId, input.categoryId);
  if (category.active === false) throw unprocessable("Catégorie inactive", { field: "categoryId" });
  const item = await MenuItem.create({
    restaurantId: oid(restaurantId),
    categoryId: oid(input.categoryId),
    name: input.name,
    ...(input.description !== undefined ? { description: input.description } : {}),
    priceXof: input.priceXof,
    ...(input.available !== undefined ? { available: input.available } : {}),
    ...(input.photo !== undefined ? { photo: input.photo } : {}),
    ...(input.ingredients !== undefined ? { ingredients: input.ingredients } : {}),
  });
  return item.toObject();
}

export async function updateItem(restaurantId: string, itemId: string, input: UpdateItemInput) {
  await findOwnedItem(restaurantId, itemId);
  const set: Record<string, unknown> = {};
  if (input.categoryId !== undefined) {
    const category = await findOwnedCategory(restaurantId, input.categoryId);
    if (category.active === false) throw unprocessable("Catégorie inactive", { field: "categoryId" });
    set.categoryId = oid(input.categoryId);
  }
  if (input.name !== undefined) set.name = input.name;
  if (input.description !== undefined) set.description = input.description;
  if (input.priceXof !== undefined) set.priceXof = input.priceXof;
  if (input.available !== undefined) set.available = input.available;
  if (input.photo !== undefined) set.photo = input.photo;
  if (input.ingredients !== undefined) set.ingredients = input.ingredients;
  const updated = await MenuItem.findOneAndUpdate(
    { _id: oid(itemId), restaurantId: oid(restaurantId) },
    { $set: set },
    { new: true },
  ).lean();
  if (!updated) throw notFound("Plat introuvable");
  return updated;
}

// DELETE = disponible=false par défaut ; permanent=true retire le plat du menu.
export async function deleteItem(restaurantId: string, itemId: string, permanent: boolean) {
  await findOwnedItem(restaurantId, itemId);
  if (permanent) {
    await MenuItem.deleteOne({ _id: oid(itemId), restaurantId: oid(restaurantId) });
    return { id: itemId, deleted: true };
  }
  await MenuItem.updateOne(
    { _id: oid(itemId), restaurantId: oid(restaurantId) },
    { $set: { available: false } },
  );
  return { id: itemId, available: false };
}
