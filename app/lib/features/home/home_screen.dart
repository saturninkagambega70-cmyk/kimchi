import 'package:flutter/material.dart';
import '../../core/theme/kimchi_icons.dart';
import 'package:provider/provider.dart';

import '../../app/item_routes.dart';
import '../../core/data/catalog.dart';
import '../../core/i18n/i18n.dart';
import '../../core/layout/kimchi_layout.dart';
import '../../core/models/models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/money.dart';
import '../../widgets/category_icon.dart';
import '../../widgets/dish_card.dart';
import '../../widgets/press_scale.dart';
import '../../widgets/restaurant_card.dart';
import '../../widgets/stagger.dart';
import '../categories/category_screen.dart';
import 'widgets/promo_banner.dart';

/// Home client — portage de `home/page.tsx` : salutation chaleureuse, pilule de
/// recherche vers la recherche, rail d'icones de categories arrondies (les 3
/// piliers), plats recents a re-commander (DishCard), puis les cartes photo
/// des restaurants de la zone qui montent en marches de 60 ms. Etats honnetes
/// seulement — pas de mur de connexion, pas de faux listings.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  /// Plats recents statiques — en production ils viennent de l'historique
  /// (commentaire du web garde tel quel).
  static const _recentDishes = [
    (
      id: 'item_awa_riz_gras',
      restaurantName: 'Chez Awa',
      dishName: 'Riz gras poulet',
      detail: 'Il y a 2 jours',
      photo: 'assets/photos/riz-gras.jpg',
    ),
    (
      id: 'item_awa_to_gombo',
      restaurantName: 'Chez Awa',
      dishName: 'Tô sauce gombo',
      detail: 'Il y a 2 sem.',
      photo: 'assets/photos/to-gombo.jpg',
    ),
    (
      id: 'item_baobab_poulet_braise',
      restaurantName: 'Le Baobab',
      dishName: 'Poulet bicyclette braisé',
      detail: 'La semaine dernière',
      photo: 'assets/photos/brochettes.jpg',
    ),
    (
      id: 'item_baobab_gingembre',
      restaurantName: 'Le Baobab',
      dishName: 'Jus de gingembre',
      detail: 'Il y a 3 jours',
      photo: 'assets/photos/bissap.jpg',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final cards = Catalog.restaurants
        .where((r) => r.zoneId == state.zoneId)
        .toList();

    // Decouverte — plats et boissons reels du catalogue, scopes a la zone
    // (jamais de faux listings : que des items existants, comme le rail
    // « Commander a nouveau » mais sans historique).
    final zoneIds = cards.map((r) => r.id).toSet();
    final discoverDishes = Catalog.items
        .where(
          (i) =>
              zoneIds.contains(i.restaurantId) &&
              (i.categoryId.contains('plat') ||
                  i.categoryId.contains('grillade')),
        )
        .take(6)
        .toList();
    final discoverDrinks = Catalog.items
        .where(
          (i) =>
              zoneIds.contains(i.restaurantId) &&
              i.categoryId.contains('boisson'),
        )
        .toList();

    // SafeArea haute : sans AppBar globale sur cet onglet, le contenu ne
    // doit pas remonter sous la barre d'etat du telephone.
    return SafeArea(
      top: true,
      bottom: false,
      child: SingleChildScrollView(
        padding: KimchiLayout.pagePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Banniere promo — carousel auto (texte + photo, fond deep) ────
            // Le slide 1 reprend la salutation (« Bon appetit / Que
            // mangez-vous ? ») ; les autres ne montrent que des infos reelles
            // (nombre de restos de la zone, re-commande) — jamais de fausse
            // promo ni de reduction inventee.
            Stagger(
              index: 0,
              child: KimchiPromoBanner(
                restaurantCount: cards.length,
                onTap: () => context.read<AppState>().goToTab(AppState.tabSearch),
              ),
            ),
            const SizedBox(height: 20),

            // ── Pilule de recherche ────────────────────────────────────────────
            Stagger(
              index: 1,
              child: PressScale(
                onTap: () =>
                    context.read<AppState>().goToTab(AppState.tabSearch),
                child: Container(
                  height: 50,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: KimchiColors.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: KimchiColors.sandStrong),
                    boxShadow: KimchiShadows.card,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: KimchiColors.sand.withValues(alpha: 0.5),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          LucideIcons.search,
                          size: 18,
                          color: KimchiColors.inkSoft,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          t('client.search.label'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: KimchiTheme.body.copyWith(
                            fontSize: 14,
                            color: KimchiColors.inkSoft,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // ── Rail des categories piliers ───────────────────────────────────
            Stagger(
              index: 2,
              child: SizedBox(
                height: 86,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: Catalog.coreCategories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final (name, slug) = Catalog.coreCategories[index];
                    return _CategoryTile(name: name, slug: slug);
                  },
                ),
              ),
            ),
            const SizedBox(height: 20),

            // ── Commander a nouveau — rail horizontal ────────────────────────
            Stagger(
              index: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          t('client.home.orderAgain'),
                          style: KimchiTheme.h2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _SeeAllLink(tab: AppState.tabOrders),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 106,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _recentDishes.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final dish = _recentDishes[index];
                        final item = Catalog.itemById(dish.id);
                        return DishCard(
                          photoAsset: dish.photo,
                          title: dish.dishName,
                          subtitle: '${dish.restaurantName} • ${dish.detail}',
                          priceLabel: item != null
                              ? formatXof(item.priceXof)
                              : '',
                          onTap: () => openItemPage(context, dish.id),
                          dishId: dish.id,
                          onQuickAdd: item == null
                              ? null
                              : () => context
                                  .read<AppState>()
                                  .addLine(item),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // ── Pres de chez vous ────────────────────────────────────────────
            if (cards.isEmpty)
              const EmptyZone()
            else
              Stagger(
                index: 4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t('client.home.nearYou'),
                                style: KimchiTheme.h2,
                              ),
                              // Reproduite telle quelle du web (en dur la aussi).
                              const Text(
                                'Livraison dès 1 000 FCFA · Ouverts maintenant',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: KimchiColors.inkSoft,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const _SeeAllLink(tab: AppState.tabSearch),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _RestaurantSection(cards: cards),
                  ],
                ),
              ),

            // ── Plats a decouvrir — meme rail que « Commander a nouveau » ───
            if (discoverDishes.isNotEmpty) ...[
              const SizedBox(height: 20),
              _DiscoveryRail(
                index: 5,
                titleKey: 'client.home.discoverDishes',
                items: discoverDishes,
              ),
            ],

            // ── Boissons fraiches ────────────────────────────────────────────
            if (discoverDrinks.isNotEmpty) ...[
              const SizedBox(height: 20),
              _DiscoveryRail(
                index: 6,
                titleKey: 'client.home.discoverDrinks',
                items: discoverDrinks,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Rail de decouverte — meme anatomie que « Commander a nouveau » (DishCard
/// horizontales 90px) : titre h2 + plats/boissons reels du catalogue, tap
/// vers la fiche plat. Masque si la zone n'a rien a montrer.
class _DiscoveryRail extends StatelessWidget {
  const _DiscoveryRail({
    required this.index,
    required this.titleKey,
    required this.items,
  });

  final int index;
  final String titleKey;
  final List<MenuItemModel> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Stagger(
      index: index,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t(titleKey), style: KimchiTheme.h2),
          const SizedBox(height: 12),
          SizedBox(
            height: 106,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, i) {
                final item = items[i];
                final restaurant = Catalog.restaurantById(item.restaurantId);
                return DishCard(
                  photoAsset: item.photoAsset,
                  title: item.name,
                  subtitle: restaurant?.name ?? '',
                  priceLabel: formatXof(item.priceXof),
                  onTap: () => openItemPage(context, item.id),
                  dishId: item.id,
                  onQuickAdd: () =>
                      context.read<AppState>().addLine(item),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Liste / grille restaurants selon la largeur (1 col phone, 2–3 desktop).
class _RestaurantSection extends StatelessWidget {
  const _RestaurantSection({required this.cards});

  final List<RestaurantModel> cards;

  @override
  Widget build(BuildContext context) {
    final cols = KimchiLayout.cardColumns(context);
    if (cols == 1) {
      return SizedBox(
        height: 250,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: cards.length,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (context, index) => SizedBox(
            width: 320,
            child: RestaurantCardView(
              restaurant: cards[index],
              layout: RestaurantCardLayout.horizontal,
            ),
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final gap = 12.0;
        final tileW = (constraints.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final restaurant in cards)
              SizedBox(
                width: tileW,
                child: RestaurantCardView(
                  restaurant: restaurant,
                  layout: RestaurantCardLayout.vertical,
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Lien « Voir tout » — texte primary, chevron discret.
class _SeeAllLink extends StatelessWidget {
  const _SeeAllLink({required this.tab});

  final int tab;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: () => context.read<AppState>().goToTab(tab),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            t('client.home.seeAll'),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: KimchiColors.primary,
            ),
          ),
          const Icon(LucideIcons.chevronRight, size: 14, color: KimchiColors.primary),
        ],
      ),
    );
  }
}

/// Tuile categorie du rail — carre arrondi x2l, bordure, icone primary.
class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.name, required this.slug});

  final String name;
  final String slug;

  @override
  Widget build(BuildContext context) {
    final icon = categoryIcon(name);
    return PressScale(
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => CategoryScreen(slug: slug))),
      child: SizedBox(
        width: 80,
        child: Column(
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: KimchiColors.surface,
                borderRadius: BorderRadius.circular(KimchiRadius.xl),
                border: Border.all(color: KimchiColors.sandStrong),
                boxShadow: KimchiShadows.card,
              ),
              child: Center(
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: KimchiColors.sand.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(KimchiRadius.lg),
                  ),
                  child: Icon(icon, size: 24, color: KimchiColors.primary),
                ),
              ),
            ),
            const SizedBox(height: 7),
            SizedBox(
              width: 80,
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: KimchiTheme.caption.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                  letterSpacing: -0.1,
                  color: KimchiColors.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
