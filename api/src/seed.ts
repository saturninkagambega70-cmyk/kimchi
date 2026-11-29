import argon2 from "argon2";
import { connectDb } from "./lib/db.js";
import { Restaurant } from "./modules/catalog/restaurant.model.js";
import { MenuCategory, MenuItem } from "./modules/catalog/menu.model.js";
import { Zone } from "./modules/catalog/zone.model.js";
import { User } from "./modules/auth/user.model.js";

// Seed minimal : 4 zones (zones connues de l'app), 2 restaurants + menus.
// Comptes de test locaux (admin + restaurateur lié à Chez Awa) : voir plus bas.
const ZONES = [
  { id: "ouaga-2000", name: "Ouaga 2000", centerLat: 12.3651, centerLng: -1.5419, radiusKm: 5 },
  { id: "centre-ville", name: "Centre-ville", centerLat: 12.3686, centerLng: -1.5197, radiusKm: 4 },
  { id: "gounghin", name: "Gounghin", centerLat: 12.3499, centerLng: -1.531, radiusKm: 4 },
  // Koudougou : centre et rayon cohérents avec `core/map/kimchi_map.dart`
  // (bbox ~8 km) pour que la carte et le catalogue parlent la même langue.
  { id: "koudougou", name: "Koudougou", centerLat: 12.2526, centerLng: -2.3627, radiusKm: 8 },
];

async function main() {
  await connectDb();
  for (const z of ZONES) await Zone.updateOne({ id: z.id }, { $set: z }, { upsert: true });

  const awa = await Restaurant.findOneAndUpdate(
    { name: "Chez Awa" },
    {
      $set: {
        zoneId: "ouaga-2000", address: "Av. Kwame Nkrumah", minOrderXof: 1000,
        prepTimeMin: 20, deliveryFeeXof: 500, openHourMinutes: 480, closeHourMinutes: 1320,
        acceptingOrders: true, photos: [],
      },
    },
    { upsert: true, new: true },
  );
  const baobab = await Restaurant.findOneAndUpdate(
    { name: "Le Baobab" },
    {
      $set: {
        zoneId: "ouaga-2000", address: "Rue de la Mosquée", minOrderXof: 1500,
        prepTimeMin: 25, deliveryFeeXof: 500, openHourMinutes: 480, closeHourMinutes: 1320,
        acceptingOrders: true, photos: [],
      },
    },
    { upsert: true, new: true },
  );

  for (const [rest, catName, items] of [
    [awa, "Plats", [
      { name: "Riz gras", description: "Riz aux tomates, viande et légumes", priceXof: 1500 },
      { name: "Poulet bicyclette", description: "Poulet grillé sauce arachide", priceXof: 2000 },
      { name: "Alloco poisson", description: "Banane plantain et capitaine frit", priceXof: 2500 },
    ]],
    [baobab, "Grillades", [
      { name: "Brochettes mixte", description: "Bœuf et poulet au charbon", priceXof: 1800 },
      { name: "Poisson braisé", description: "Silure braisé aux épices", priceXof: 3000 },
    ]],
  ] as const) {
    const cat = await MenuCategory.findOneAndUpdate(
      { restaurantId: rest._id, name: catName },
      { $setOnInsert: { restaurantId: rest._id, name: catName, sortOrder: 0 } },
      { upsert: true, new: true },
    );
    for (const it of items) {
      await MenuItem.updateOne(
        { restaurantId: rest._id, name: it.name },
        { $set: { ...it, restaurantId: rest._id, categoryId: cat._id, available: true } },
        { upsert: true },
      );
    }
  }

  // Comptes de test locaux. Le filtre sur `email` (unique) + upsert rend le seed
  // idempotent : rejouer le script ne duplique jamais et rétablit le même état
  // (identifiants, rôle et rattachement restaurateur) à chaque exécution.
  const testUsers = [
    {
      email: "admin@kimchi.bf", password: "Admin1234!", name: "Admin Kimchi",
      role: "admin", restaurant: null,
    },
    {
      email: "chezawa@kimchi.bf", password: "Resto1234!", name: "Chez Awa",
      role: "restaurant", restaurant: awa,
    },
    {
      email: "client@kimchi.bf", password: "Client1234!", name: "Client Demo",
      role: "customer", restaurant: null,
    },
  ];
  for (const u of testUsers) {
    const passwordHash = await argon2.hash(u.password, { type: argon2.argon2id });
    await User.updateOne(
      { email: u.email },
      {
        $set: {
          email: u.email,
          passwordHash,
          name: u.name,
          role: u.role,
          ...(u.restaurant ? { restaurantId: u.restaurant._id } : {}),
        },
      },
      { upsert: true },
    );
  }

  console.log(
    "Seed terminé :", ZONES.length, "zones, 2 restaurants, menus, 3 comptes de test.",
  );
  process.exit(0);
}

main().catch((e) => { console.error(e); process.exit(1); });
