import '../models/models.dart';

/// Catalogue mock — portage fidele de `kimchi-client-web/src/db/seed.ts`
/// (Chez Awa + Le Baobab). Les chemins photo (`/photos/x.jpg` en web) deviennent
/// des assets (`assets/photos/x.jpg`).
abstract final class Catalog {
  static const zones = [
    ClientZone(id: 'ouaga-2000', lat: 12.3651, lng: -1.5419),
    ClientZone(id: 'centre-ville', lat: 12.3686, lng: -1.5197),
    ClientZone(id: 'gounghin', lat: 12.3499, lng: -1.5310),
    // 4e zone couverte : le rayon et la bbox vivent dans `core/map/kimchi_map`.
    ClientZone(id: 'koudougou', lat: 12.2526, lng: -2.3627),
  ];

  static const restaurants = [
    RestaurantModel(
      id: 'rest_chez_awa',
      name: 'Chez Awa',
      zoneId: 'ouaga-2000',
      zoneCenterLat: 12.3714,
      zoneCenterLng: -1.5197,
      zoneRadiusKm: 5,
      minOrderXof: 1000,
      prepTimeMin: 20,
      photos: ['assets/photos/chez-awa.jpg'],
      openHourMinutes: 8 * 60,
      closeHourMinutes: 22 * 60,
      pickupEnabled: true,
      fullCodEnabled: true,
    ),
    RestaurantModel(
      id: 'rest_le_baobab',
      name: 'Le Baobab',
      zoneId: 'ouaga-2000',
      zoneCenterLat: 12.3686,
      zoneCenterLng: -1.5197,
      zoneRadiusKm: 5,
      minOrderXof: 1500,
      prepTimeMin: 25,
      // Photo propre — le seed web donnait aussi chez-awa.jpg au Baobab
      // (doublon visuel : deux cartes identiques sous « Populaires »).
      photos: ['assets/photos/brochettes.jpg'],
      openHourMinutes: 8 * 60,
      closeHourMinutes: 22 * 60,
      pickupEnabled: true,
      fullCodEnabled: true,
    ),
  ];

  static const categories = [
    MenuCategoryModel(
      id: 'cat_awa_plats',
      restaurantId: 'rest_chez_awa',
      name: 'Plats',
    ),
    MenuCategoryModel(
      id: 'cat_awa_boissons',
      restaurantId: 'rest_chez_awa',
      name: 'Boissons',
    ),
    MenuCategoryModel(
      id: 'cat_baobab_grillades',
      restaurantId: 'rest_le_baobab',
      name: 'Grillades',
    ),
    MenuCategoryModel(
      id: 'cat_baobab_boissons',
      restaurantId: 'rest_le_baobab',
      name: 'Boissons',
    ),
    MenuCategoryModel(
      id: 'cat_awa_boulangerie',
      restaurantId: 'rest_chez_awa',
      name: 'Boulangerie',
    ),
    MenuCategoryModel(
      id: 'cat_awa_desserts',
      restaurantId: 'rest_chez_awa',
      name: 'Desserts',
    ),
  ];

  static const coreCategories = [
    ('Plats', 'plats'),
    ('Boissons', 'boissons'),
    ('Boulangerie', 'boulangerie'),
    ('Dessert', 'dessert'),
  ];

  static RestaurantModel? restaurantById(String id) {
    for (final r in restaurants) {
      if (r.id == id) return r;
    }
    return null;
  }

  static List<MenuItemModel> itemsOfRestaurant(String restaurantId) =>
      items.where((item) => item.restaurantId == restaurantId).toList();

  static List<MenuCategoryModel> categoriesOf(String restaurantId) =>
      categories.where((c) => c.restaurantId == restaurantId).toList();

  static MenuItemModel? itemById(String id) {
    for (final item in items) {
      if (item.id == id) return item;
    }
    return null;
  }

  static const items = [
    // ── Chez Awa — Plats ───────────────────────────────────────────────────
    MenuItemModel(
      id: 'item_awa_riz_gras',
      restaurantId: 'rest_chez_awa',
      categoryId: 'cat_awa_plats',
      name: 'Riz gras poulet',
      description: 'Riz au gras, poulet, sauce tomate-oignon.',
      priceXof: 2500,
      available: true,
      photoAsset: 'assets/photos/riz-gras.jpg',
      ingredients: ['Riz', 'Poulet', 'Sauce tomate-oignon'],
    ),
    MenuItemModel(
      id: 'item_awa_to_gombo',
      restaurantId: 'rest_chez_awa',
      categoryId: 'cat_awa_plats',
      name: 'Tô sauce gombo',
      description: 'Tô de mil avec sauce gombo.',
      priceXof: 2000,
      available: true,
      photoAsset: 'assets/photos/to-gombo.jpg',
      ingredients: ['Tô de mil', 'Sauce gombo'],
    ),
    MenuItemModel(
      id: 'item_awa_brochettes',
      restaurantId: 'rest_chez_awa',
      categoryId: 'cat_awa_plats',
      name: 'Brochettes (3 pièces)',
      description: 'Brochettes de bœuf grillé, piment au choix.',
      priceXof: 1500,
      available: false,
      photoAsset: 'assets/photos/brochettes.jpg',
      ingredients: ['Bœuf grillé', 'Piment'],
    ),
    MenuItemModel(
      id: 'item_awa_attieke',
      restaurantId: 'rest_chez_awa',
      categoryId: 'cat_awa_plats',
      name: 'Attiéké garba au poisson braisé',
      description:
          'Semoule de manioc cuite à la vapeur, tranche de thon braisé, piments et oignons.',
      priceXof: 3000,
      available: true,
      photoAsset: 'assets/photos/riz-gras.jpg',
      ingredients: ['Attiéké', 'Thon braisé', 'Piment', 'Oignons'],
    ),
    MenuItemModel(
      id: 'item_awa_salade',
      restaurantId: 'rest_chez_awa',
      categoryId: 'cat_awa_plats',
      name: 'Salade maraîchère fraîcheur',
      description:
          'Tomates locales, concombres, carottes râpées, vinaigrette maison.',
      priceXof: 1500,
      available: true,
      photoAsset: 'assets/photos/to-gombo.jpg',
      ingredients: ['Tomates', 'Concombres', 'Carottes', 'Vinaigrette'],
    ),
    MenuItemModel(
      id: 'item_awa_soupe',
      restaurantId: 'rest_chez_awa',
      categoryId: 'cat_awa_plats',
      name: 'Soupe de bœuf aux épices locales',
      description:
          'Bouillon mijoté aux herbes du pays et morceaux de bœuf tendre.',
      priceXof: 2000,
      available: true,
      photoAsset: 'assets/photos/to-gombo.jpg',
      ingredients: ['Bœuf', 'Herbes du pays', 'Bouillon'],
    ),
    MenuItemModel(
      id: 'item_awa_alloco',
      restaurantId: 'rest_chez_awa',
      categoryId: 'cat_awa_plats',
      name: 'Alloco bananes plantain frites',
      description:
          "Bananes mûres frites à l'huile végétale, sauce piment douce.",
      priceXof: 1000,
      available: true,
      photoAsset: 'assets/photos/brochettes.jpg',
      ingredients: ['Plantain', 'Huile végétale', 'Sauce piment'],
    ),
    MenuItemModel(
      id: 'item_awa_beignets',
      restaurantId: 'rest_chez_awa',
      categoryId: 'cat_awa_plats',
      name: 'Beignets doux maison (5 pcs)',
      description: "Beignets traditionnels dorés, croustillants à l'extérieur.",
      priceXof: 500,
      available: true,
      photoAsset: 'assets/photos/riz-gras.jpg',
      ingredients: ['Farine', 'Sucre'],
    ),
    // ── Chez Awa — Boissons ────────────────────────────────────────────────
    MenuItemModel(
      id: 'item_awa_bissap',
      restaurantId: 'rest_chez_awa',
      categoryId: 'cat_awa_boissons',
      name: 'Bissap 50 cl',
      description: "Jus d'hibiscus frais.",
      priceXof: 500,
      available: true,
      photoAsset: 'assets/photos/bissap.jpg',
      ingredients: ['Hibiscus'],
    ),
    // ── Le Baobab — Grillades ─────────────────────────────────────────────
    MenuItemModel(
      id: 'item_baobab_poulet_braise',
      restaurantId: 'rest_le_baobab',
      categoryId: 'cat_baobab_grillades',
      name: 'Poulet bicyclette braisé',
      description: 'Poulet local braisé au feu de bois, oignons et piment.',
      priceXof: 4000,
      available: true,
      photoAsset: 'assets/photos/brochettes.jpg',
      ingredients: ['Poulet bicyclette', 'Oignons', 'Piment'],
    ),
    MenuItemModel(
      id: 'item_baobab_to',
      restaurantId: 'rest_le_baobab',
      categoryId: 'cat_baobab_grillades',
      name: 'Tô traditionnel',
      description: 'Tô de mil sauce gombo fraîche.',
      priceXof: 1500,
      available: true,
      photoAsset: 'assets/photos/to-gombo.jpg',
      ingredients: ['Tô de mil', 'Sauce gombo'],
    ),
    MenuItemModel(
      id: 'item_baobab_burger',
      restaurantId: 'rest_le_baobab',
      categoryId: 'cat_baobab_grillades',
      name: 'Burger savane au bœuf braisé',
      description:
          'Pain artisanal, steak haché grillé au feu de bois, oignons caramélisés.',
      priceXof: 3500,
      available: true,
      photoAsset: 'assets/photos/brochettes.jpg',
      ingredients: ['Pain artisanal', 'Steak haché', 'Oignons caramélisés'],
    ),
    MenuItemModel(
      id: 'item_baobab_pizza',
      restaurantId: 'rest_le_baobab',
      categoryId: 'cat_baobab_grillades',
      name: 'Pizza braisée bœuf & poivrons',
      description:
          'Pâte croustillante, sauce tomate fraîche, viande hachée épicée, fromage.',
      priceXof: 4500,
      available: true,
      photoAsset: 'assets/photos/riz-gras.jpg',
      ingredients: ['Pâte', 'Sauce tomate', 'Viande hachée', 'Fromage'],
    ),
    MenuItemModel(
      id: 'item_baobab_fruits_mer',
      restaurantId: 'rest_le_baobab',
      categoryId: 'cat_baobab_grillades',
      name: 'Gambas grillées au piment doux',
      description:
          "Fruits de mer marinés à l'ail et persil, cuits à la braise.",
      priceXof: 5000,
      available: true,
      photoAsset: 'assets/photos/brochettes.jpg',
      ingredients: ['Gambas', 'Ail', 'Persil'],
    ),
    MenuItemModel(
      id: 'item_baobab_pain',
      restaurantId: 'rest_le_baobab',
      categoryId: 'cat_baobab_grillades',
      name: 'Pain baguette traditionnel céréales',
      description: 'Pain complet artisanal cuit chaque matin.',
      priceXof: 400,
      available: true,
      photoAsset: 'assets/photos/to-gombo.jpg',
      ingredients: ['Farine complète', 'Céréales'],
    ),
    MenuItemModel(
      id: 'item_baobab_chocolat',
      restaurantId: 'rest_le_baobab',
      categoryId: 'cat_baobab_grillades',
      name: "Gâteau moelleux cacao d'Afrique",
      description: 'Dessert gourmand pur chocolat fondant.',
      priceXof: 1500,
      available: true,
      photoAsset: 'assets/photos/riz-gras.jpg',
      ingredients: ['Chocolat', 'Cacao'],
    ),
    // ── Le Baobab — Boissons ───────────────────────────────────────────────
    MenuItemModel(
      id: 'item_baobab_gingembre',
      restaurantId: 'rest_le_baobab',
      categoryId: 'cat_baobab_boissons',
      name: 'Jus de gingembre',
      description: 'Jus naturel au gingembre et menthe.',
      priceXof: 600,
      available: true,
      photoAsset: 'assets/photos/bissap.jpg',
      ingredients: ['Gingembre', 'Menthe'],
    ),
    // ── Chez Awa — Boulangerie (produits démo) ─────────────────────────────
    MenuItemModel(
      id: 'item_awa_croissant',
      restaurantId: 'rest_chez_awa',
      categoryId: 'cat_awa_boulangerie',
      name: 'Croissant au beurre',
      description: 'Croissant feuilleté pur beurre, cuit chaque matin.',
      priceXof: 500,
      available: true,
      photoAsset: 'assets/photos/brochettes.jpg',
      ingredients: ['Farine', 'Beurre'],
    ),
    MenuItemModel(
      id: 'item_awa_pain_chocolat',
      restaurantId: 'rest_chez_awa',
      categoryId: 'cat_awa_boulangerie',
      name: 'Pain au chocolat',
      description: 'Viennoiserie moelleuse aux bâtons de chocolat.',
      priceXof: 700,
      available: true,
      photoAsset: 'assets/photos/riz-gras.jpg',
      ingredients: ['Farine', 'Chocolat'],
    ),
    MenuItemModel(
      id: 'item_awa_baguette',
      restaurantId: 'rest_chez_awa',
      categoryId: 'cat_awa_boulangerie',
      name: 'Baguette tradition',
      description: 'Pain croustillant pétri et cuit sur place.',
      priceXof: 400,
      available: true,
      photoAsset: 'assets/photos/to-gombo.jpg',
      ingredients: ['Farine', 'Eau', 'Sel'],
    ),
    // ── Chez Awa — Desserts (produits démo) ─────────────────────────────────
    MenuItemModel(
      id: 'item_awa_gateau_vanille',
      restaurantId: 'rest_chez_awa',
      categoryId: 'cat_awa_desserts',
      name: 'Gâteau vanille coco',
      description: 'Gâteau moelleux à la vanille et noix de coco râpée.',
      priceXof: 1500,
      available: true,
      photoAsset: 'assets/photos/riz-gras.jpg',
      ingredients: ['Vanille', 'Noix de coco', 'Farine'],
    ),
    MenuItemModel(
      id: 'item_awa_salade_fruits',
      restaurantId: 'rest_chez_awa',
      categoryId: 'cat_awa_desserts',
      name: 'Salade de fruits de saison',
      description: 'Mangue, ananas, banane et papaye du marché.',
      priceXof: 1000,
      available: true,
      photoAsset: 'assets/photos/bissap.jpg',
      ingredients: ['Mangue', 'Ananas', 'Banane', 'Papaye'],
    ),
    MenuItemModel(
      id: 'item_awa_yaourt',
      restaurantId: 'rest_chez_awa',
      categoryId: 'cat_awa_desserts',
      name: 'Yaourt maison nature',
      description: 'Yaourt fermier brassé, pot de 250 g.',
      priceXof: 500,
      available: true,
      photoAsset: 'assets/photos/to-gombo.jpg',
      ingredients: ['Lait', 'Ferments'],
    ),
  ];
}
