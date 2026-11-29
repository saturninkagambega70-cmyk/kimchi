import '../models/models.dart';
import 'catalog.dart';

/// Portage de `src/lib/domain/menu-browse.ts` + `getCategoryPageData`.
class BrowseChip {
  const BrowseChip({
    required this.label,
    required this.slug,
    required this.sub,
  });

  final String label;
  final String slug;
  final String sub;
}

const searchBrowseChips = [
  BrowseChip(label: 'Poulet', slug: 'plats', sub: 'Poulet'),
  BrowseChip(label: 'Grillades', slug: 'plats', sub: 'Grillades'),
  BrowseChip(label: 'Local', slug: 'plats', sub: 'Local'),
  BrowseChip(label: 'Pizza', slug: 'plats', sub: 'Pizza & Pâtes'),
  BrowseChip(label: 'Burgers', slug: 'plats', sub: 'Burgers & Sandwich'),
  BrowseChip(label: 'Attiéké', slug: 'plats', sub: 'Attiéké'),
  BrowseChip(label: 'Poisson', slug: 'plats', sub: 'Poisson & Fruits de mer'),
  BrowseChip(label: 'Dessert', slug: 'dessert', sub: 'Gâteaux'),
  BrowseChip(label: 'Jus', slug: 'boissons', sub: 'Jus naturels & Locaux'),
  BrowseChip(label: 'Sodas', slug: 'boissons', sub: 'Boissons fraîches'),
];

bool _hasWord(String text, String word) {
  return RegExp(
    '(?:^|[^\\p{L}])$word(?:s)?(?=\$|[^\\p{L}])',
    unicode: true,
  ).hasMatch(text);
}

String classifyMenuSubCategory(
  String name,
  String description,
  String categoryName,
) {
  final lower = '${name.toLowerCase()} ${description.toLowerCase()}';
  final catLower = categoryName.toLowerCase();
  final isSoda =
      _hasWord(lower, 'soda') ||
      _hasWord(lower, 'cola') ||
      _hasWord(lower, 'fanta') ||
      _hasWord(lower, 'coca') ||
      _hasWord(lower, 'eau');
  final isJuice =
      _hasWord(lower, 'jus') ||
      lower.contains('bissap') ||
      lower.contains('gingembre');

  if (catLower == 'boissons' || isSoda || isJuice) {
    return isSoda ? 'Boissons fraîches' : 'Jus naturels & Locaux';
  }
  if (lower.contains('gâteau') ||
      lower.contains('gateau') ||
      lower.contains('dessert') ||
      lower.contains('chocolat')) {
    return 'Dessert & Douceurs';
  }
  if (lower.contains('poulet')) return 'Poulet';
  if (lower.contains('attiéké') ||
      lower.contains('attieke') ||
      lower.contains('garba')) {
    return 'Attiéké';
  }
  if (lower.contains('poisson') ||
      lower.contains('carpe') ||
      lower.contains('capitaine') ||
      lower.contains('crevette') ||
      lower.contains('gamba')) {
    return 'Poisson & Fruits de mer';
  }
  if (lower.contains('burger') || lower.contains('sandwich')) {
    return 'Burgers & Sandwich';
  }
  if (lower.contains('pizza') ||
      lower.contains('pâte') ||
      lower.contains('pate')) {
    return 'Pizza & Pâtes';
  }
  // Le nom fait foi : une catégorie « Grillades » contient aussi du tô.
  // Seules les mentions explicites de grillade classent ici.
  if (lower.contains('brochette') ||
      lower.contains('grill') ||
      lower.contains('brais')) {
    return 'Grillades';
  }
  if (lower.contains('soupe')) return 'Soupes';
  if (lower.contains('alloco') ||
      lower.contains('frite') ||
      lower.contains('accompagnement')) {
    return 'Fritures & Accompagnements';
  }
  if (lower.contains('salade') ||
      lower.contains('végé') ||
      lower.contains('vege')) {
    return 'Salades & Végétarien';
  }
  if (catLower.contains('plat') ||
      lower.contains('tô') ||
      lower.contains('riz') ||
      lower.contains('sauce')) {
    return 'Local';
  }
  return 'Local';
}

class CategoryDishItem {
  const CategoryDishItem({
    required this.item,
    required this.restaurantName,
    required this.subCategory,
  });

  final MenuItemModel item;
  final String restaurantName;
  final String subCategory;
}

class CategoryPageData {
  const CategoryPageData({
    required this.slug,
    required this.title,
    required this.description,
    required this.subCategories,
    required this.items,
  });

  final String slug;
  final String title;
  final String description;
  final List<String> subCategories;
  final List<CategoryDishItem> items;
}

String _categoryNameOf(MenuItemModel item) {
  for (final category in Catalog.categories) {
    if (category.id == item.categoryId) return category.name;
  }
  return '';
}

CategoryPageData? categoryPageData(String slug, String zoneId) {
  final zoneRestaurants = Catalog.restaurants
      .where((r) => r.zoneId == zoneId)
      .toList();
  if (zoneRestaurants.isEmpty) return null;
  final zoneIds = zoneRestaurants.map((r) => r.id).toSet();
  final allItems = Catalog.items
      .where((item) => zoneIds.contains(item.restaurantId))
      .toList();

  String restaurantName(String id) =>
      Catalog.restaurantById(id)?.name ?? 'Restaurant';

  if (slug == 'plats') {
    final filtered = allItems.where((item) {
      final cat = _categoryNameOf(item).toLowerCase();
      final n = item.name.toLowerCase();
      // On filtre par catégorie, pas seulement par nom : « Baguette
      // tradition » n'a pas le mot « pain » mais reste de la boulangerie.
      return cat != 'boissons' &&
          !cat.contains('boulangerie') &&
          !cat.contains('dessert') &&
          !n.contains('baguette') &&
          !n.contains('bissap') &&
          !n.contains('gingembre') &&
          !n.contains('croissant') &&
          !n.contains('pain') &&
          !n.contains('gâteau') &&
          !n.contains('gateau') &&
          !n.contains('dessert') &&
          !n.contains('chocolat') &&
          !n.contains('glace') &&
          !n.contains('yaourt') &&
          !n.contains('beignet');
    });
    return CategoryPageData(
      slug: 'plats',
      title: 'Plats cuisinés',
      description:
          'Poulet, grillades, spécialités locales, burgers, attiéké et plats du jour.',
      subCategories: const [
        'Tous',
        'Poulet',
        'Grillades',
        'Local',
        'Attiéké',
        'Poisson & Fruits de mer',
        'Burgers & Sandwich',
        'Pizza & Pâtes',
        'Soupes',
        'Salades & Végétarien',
        'Fritures & Accompagnements',
      ],
      items: [
        for (final item in filtered)
          CategoryDishItem(
            item: item,
            restaurantName: restaurantName(item.restaurantId),
            subCategory: classifyMenuSubCategory(
              item.name,
              item.description,
              _categoryNameOf(item),
            ),
          ),
      ],
    );
  }

  if (slug == 'boissons') {
    final filtered = allItems.where((item) {
      final cat = _categoryNameOf(item).toLowerCase();
      final n = item.name.toLowerCase();
      return cat == 'boissons' ||
          n.contains('jus') ||
          n.contains('bissap') ||
          n.contains('gingembre') ||
          n.contains('soda') ||
          n.contains('eau');
    });
    return CategoryPageData(
      slug: 'boissons',
      title: 'Boissons & Rafraîchissements',
      description:
          'Jus naturels maison (bissap, gingembre), boissons fraîches et rafraîchissements.',
      subCategories: const [
        'Toutes',
        'Jus naturels & Locaux',
        'Boissons fraîches',
      ],
      items: [
        for (final item in filtered)
          CategoryDishItem(
            item: item,
            restaurantName: restaurantName(item.restaurantId),
            subCategory: () {
              final classified = classifyMenuSubCategory(
                item.name,
                item.description,
                _categoryNameOf(item),
              );
              return classified == 'Boissons fraîches' ||
                      classified == 'Jus naturels & Locaux'
                  ? classified
                  : 'Jus naturels & Locaux';
            }(),
          ),
      ],
    );
  }

  if (slug == 'boulangerie') {
    final filtered = allItems.where((item) {
      final lower = '${item.name} ${item.description}'.toLowerCase();
      return lower.contains('pain') ||
          lower.contains('croissant') ||
          lower.contains('beignet') ||
          lower.contains('baguette') ||
          lower.contains('brioche');
    });
    return CategoryPageData(
      slug: 'boulangerie',
      title: 'Boulangerie',
      description: 'Pains frais, viennoiseries et beignets cuits chaque matin.',
      subCategories: const ['Toutes', 'Pains', 'Viennoiseries', 'Beignets'],
      items: [
        for (final item in filtered)
          CategoryDishItem(
            item: item,
            restaurantName: restaurantName(item.restaurantId),
            subCategory: () {
              final lower = item.name.toLowerCase();
              if (lower.contains('beignet')) return 'Beignets';
              if (lower.contains('croissant') || lower.contains('chocolat')) {
                return 'Viennoiseries';
              }
              return 'Pains';
            }(),
          ),
      ],
    );
  }

  if (slug == 'dessert') {
    final filtered = allItems.where((item) {
      final lower = '${item.name} ${item.description}'.toLowerCase();
      return lower.contains('gâteau') ||
          lower.contains('gateau') ||
          lower.contains('dessert') ||
          lower.contains('chocolat') ||
          lower.contains('glace') ||
          lower.contains('fruit') ||
          lower.contains('yaourt');
    });
    return CategoryPageData(
      slug: 'dessert',
      title: 'Desserts & Douceurs',
      description: 'Gâteaux, douceurs glacées et fruits de saison.',
      subCategories: const ['Toutes', 'Gâteaux', 'Douceurs'],
      items: [
        for (final item in filtered)
          CategoryDishItem(
            item: item,
            restaurantName: restaurantName(item.restaurantId),
            subCategory: () {
              final lower = item.name.toLowerCase();
              if (lower.contains('gâteau') ||
                  lower.contains('gateau') ||
                  lower.contains('chocolat')) {
                return 'Gâteaux';
              }
              return 'Douceurs';
            }(),
          ),
      ],
    );
  }

  return null;
}
