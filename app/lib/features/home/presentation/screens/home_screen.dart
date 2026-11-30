import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/kimchi_icons.dart';

import '../../../../app/item_routes.dart';
import '../../../../core/data/catalog.dart';
import '../../../catalog/presentation/bloc/catalog_bloc.dart';
import '../../../catalog/presentation/bloc/catalog_event.dart';
import '../../../catalog/presentation/bloc/catalog_state.dart';
import '../../../catalog/presentation/catalog_ui.dart';
import '../../../cart/presentation/cart.dart';
import '../../../orders/domain/entities/order.dart';
import '../../../orders/presentation/bloc/orders_bloc.dart';
import '../../../../core/i18n/i18n.dart';
import '../../../../core/layout/kimchi_layout.dart';
// Les entités migrées (OrderStatus, CartLine) masquent leurs homonymes du
// catalogue legacy importé plus bas pour les catégories piliers.
import '../../../../core/models/models.dart' hide CartLine, OrderStatus;
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../widgets/category_icon.dart';
import '../../../../widgets/dish_card.dart';
import '../../../../widgets/empty_state.dart';
import '../../../../widgets/press_scale.dart';
import '../../../../widgets/restaurant_card.dart';
import '../../../../widgets/stagger.dart';
import '../../../categories/presentation/screens/category_screen.dart';
import '../widgets/promo_banner.dart';
import '../../../../app/navigation.dart';
import '../../../../app/shell_cubit.dart';
import '../../../../core/utils/dates.dart';

/// Home client — portage de `home/page.tsx` : salutation chaleureuse, pilule de
/// recherche vers la recherche, rail d'icones de categories arrondies (les 3
/// piliers), plats recents a re-commander (DishCard), puis les cartes photo
/// des restaurants de la zone qui montent en marches de 60 ms. Etats honnetes
/// seulement — pas de mur de connexion, pas de faux listings.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final zoneId = currentZoneId();
    final bloc = context.read<CatalogBloc>();
    if (bloc.state.zoneId != zoneId) {
      bloc.add(CatalogZoneSelected(zoneId));
    }
  }

  /// « Commander à nouveau » vient uniquement de l'historique serveur : aucun
  /// plat mocké, aucune date relative inventée. Le prix est celui renvoyé par
  /// l'API à la commande (`unitPriceXof`), jamais un fallback à zéro.
  List<_RecentDish> _recentDishes(
    List<Order> orders,
    List<MenuItemModel> uiItems,
    Map<String, String> apiRestaurantNames,
  ) {
    final byId = <String, MenuItemModel>{
      for (final item in uiItems) item.id: item,
    };
    final seen = <String>{};
    final sorted = <Order>[...orders]
      ..sort((a, b) => b.placedAt.compareTo(a.placedAt));
    final result = <_RecentDish>[];
    for (final order in sorted) {
      if (order.status == OrderStatus.cancelled) continue;
      for (final line in order.items) {
        final item = byId[line.menuItemId];
        if (item == null || !seen.add(line.menuItemId)) continue;
        result.add(
          _RecentDish(
            item: item,
            restaurantId: order.restaurantId,
            // L'API ne snapshot pas le nom du restaurant dans la commande :
            // on le résout depuis le catalogue API chargé par `CatalogBloc`.
            restaurantName:
                apiRestaurantNames[order.restaurantId] ?? order.restaurantName,
            detail: t('client.orders.detail.placedAt', {
              'at': formatDay(order.placedAt),
            }),
            // Prix réellement payé, calculé côté serveur à la commande.
            priceXof: line.unitPriceXof,
          ),
        );
      }
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogBloc>().state;
    final orders = context.watch<OrdersBloc>().state.orders;
    final cards = restaurantsToUi(
      catalog.restaurants.where((r) => r.zoneId == currentZoneId()),
      zones: catalog.zones,
    );
    final uiItems = catalog.items.map(itemToUi).toList();
    final apiRestaurantNames = <String, String>{
      for (final restaurant in catalog.restaurants)
        restaurant.id: restaurant.name,
    };
    final recentDishes = _recentDishes(orders, uiItems, apiRestaurantNames);

    // Decouverte — plats et boissons reels de l'API, scopes a la zone.
    final zoneIds = cards.map((r) => r.id).toSet();
    final discoverDishes = uiItems
        .where(
          (i) =>
              zoneIds.contains(i.restaurantId) &&
              (i.categoryId.contains('plat') ||
                  i.categoryId.contains('grillade') ||
                  i.name.toLowerCase().contains('riz') ||
                  i.name.toLowerCase().contains('poulet') ||
                  i.name.toLowerCase().contains('brochette')),
        )
        .take(6)
        .toList();
    final discoverDrinks = uiItems
        .where(
          (i) =>
              zoneIds.contains(i.restaurantId) &&
              (i.categoryId.contains('boisson') ||
                  i.name.toLowerCase().contains('jus')),
        )
        .toList();
    final restaurantNames = <String, String>{
      for (final card in cards) card.id: card.name,
    };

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
            if (catalog.status == CatalogStatus.loading && cards.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(
                  child: CircularProgressIndicator(color: KimchiColors.primary),
                ),
              ),
            if (catalog.status == CatalogStatus.failure && cards.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: EmptyState(
                  icon: LucideIcons.alertCircle,
                  title: t('auth.errors.network'),
                  action: TextButton(
                    onPressed: () => context.read<CatalogBloc>().add(
                      const CatalogRefreshed(),
                    ),
                    child: Text(
                      t('auth.retry'),
                      style: const TextStyle(
                        color: KimchiColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            // F7 : avec un cache non vide, une panne réseau ne doit pas rester
            // invisible. On garde les cartes affichées et on ajoute un bandeau
            // discret avec retry (ou l'honnêteté « données locales »).
            if (cards.isNotEmpty &&
                (catalog.failure != null || catalog.fromCache))
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: KimchiColors.surface,
                    borderRadius: BorderRadius.circular(KimchiRadius.x2l),
                    border: Border.all(color: KimchiColors.sandStrong),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        LucideIcons.alertCircle,
                        size: 18,
                        color: KimchiColors.inkSoft,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          t(
                            catalog.failure != null
                                ? 'client.home.offlineBanner'
                                : 'client.home.cacheBanner',
                          ),
                          style: KimchiTheme.caption,
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.read<CatalogBloc>().add(
                          const CatalogRefreshed(),
                        ),
                        child: Text(
                          t('auth.retry'),
                          style: const TextStyle(
                            color: KimchiColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            // ── Banniere promo — carousel auto (texte + photo, fond deep) ────
            // Le slide 1 reprend la salutation (« Bon appetit / Que
            // mangez-vous ? ») ; les autres ne montrent que des infos reelles
            // (nombre de restos de la zone, re-commande) — jamais de fausse
            // promo ni de reduction inventee.
            Stagger(
              index: 0,
              child: KimchiPromoBanner(
                restaurantCount: cards.length,
                onTap: () => openTab(context, ShellCubit.tabSearch),
              ),
            ),
            const SizedBox(height: 20),

            // ── Pilule de recherche ────────────────────────────────────────────
            Stagger(
              index: 1,
              child: PressScale(
                onTap: () => openTab(context, ShellCubit.tabSearch),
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
            // ── Commander a nouveau — rail horizontal ────────────────────────
            // Aucune commande passée (ou catalogue pas encore chargé) : la
            // section est masquée plutôt que d'afficher des plats inventés.
            if (recentDishes.isNotEmpty) ...[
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
                        _SeeAllLink(tab: ShellCubit.tabOrders),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 106,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: recentDishes.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          final dish = recentDishes[index];
                          return DishCard(
                            photoAsset: dish.item.photoAsset,
                            title: dish.item.name,
                            subtitle: '${dish.restaurantName} • ${dish.detail}',
                            priceLabel: formatXof(dish.priceXof),
                            onTap: () => openItemPage(
                              context,
                              dish.item.id,
                              restaurantId: dish.restaurantId,
                            ),
                            dishId: dish.item.id,
                            available: dish.item.available,
                            onQuickAdd: dish.item.available
                                ? () => context.read<CartCubit>().add(
                                    CartLine(
                                      itemId: dish.item.id,
                                      restaurantId: dish.restaurantId,
                                      name: dish.item.name,
                                      priceXof: dish.priceXof,
                                      quantity: 1,
                                      photo: dish.item.photoAsset,
                                    ),
                                  )
                                : null,
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],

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
                              Text(
                                t('client.home.deliveryOpenHint'),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: KimchiColors.inkSoft,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const _SeeAllLink(tab: ShellCubit.tabSearch),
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
                restaurantNames: restaurantNames,
              ),
            ],

            // ── Boissons fraiches ────────────────────────────────────────────
            if (discoverDrinks.isNotEmpty) ...[
              const SizedBox(height: 20),
              _DiscoveryRail(
                index: 6,
                titleKey: 'client.home.discoverDrinks',
                items: discoverDrinks,
                restaurantNames: restaurantNames,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Plat réellement commandé, enrichi depuis le catalogue API (photo, nom,
/// disponibilité). Le prix vient de la commande serveur, pas du mock legacy.
class _RecentDish {
  const _RecentDish({
    required this.item,
    required this.restaurantId,
    required this.restaurantName,
    required this.detail,
    required this.priceXof,
  });

  final MenuItemModel item;
  final String restaurantId;
  final String restaurantName;
  final String detail;
  final int priceXof;
}

/// Rail de decouverte — meme anatomie que « Commander a nouveau » (DishCard
/// horizontales 90px) : titre h2 + plats/boissons reels du catalogue, tap
/// vers la fiche plat. Masque si la zone n'a rien a montrer.
class _DiscoveryRail extends StatelessWidget {
  const _DiscoveryRail({
    required this.index,
    required this.titleKey,
    required this.items,
    required this.restaurantNames,
  });

  final int index;
  final String titleKey;
  final List<MenuItemModel> items;
  final Map<String, String> restaurantNames;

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
                return DishCard(
                  photoAsset: item.photoAsset,
                  title: item.name,
                  subtitle: restaurantNames[item.restaurantId] ?? '',
                  priceLabel: formatXof(item.priceXof),
                  onTap: () => openItemPage(
                    context,
                    item.id,
                    restaurantId: item.restaurantId,
                  ),
                  dishId: item.id,
                  available: item.available,
                  onQuickAdd: item.available
                      ? () => context.read<CartCubit>().add(
                          cartLineFromMenuItem(item),
                        )
                      : null,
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
      onTap: () => openTab(context, tab),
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
          const Icon(
            LucideIcons.chevronRight,
            size: 14,
            color: KimchiColors.primary,
          ),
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
                  // Le thème force une hauteur de ligne de 16/12 : sous un
                  // textScaler 1.35 la tuile débordait de 5 px. On ancre la
                  // ligne à 1x pour garder le rail à 86 px sans couper texte.
                  height: 1,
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
