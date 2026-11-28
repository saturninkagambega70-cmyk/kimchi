import 'package:flutter/material.dart';
import '../../core/theme/kimchi_icons.dart';
import 'package:provider/provider.dart';

import '../../app/item_routes.dart';
import '../../app/navigation.dart';
import '../../core/data/catalog.dart';
import '../../core/models/models.dart';
import '../../core/i18n/i18n.dart';
import '../../core/layout/kimchi_layout.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/money.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/favorite_button.dart';
import '../../widgets/press_scale.dart';
import '../restaurant/restaurant_screen.dart';

/// Favoris — portage de `favoris/page.tsx` : restaurants et plats preferes.
class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final restaurants = Catalog.restaurants
        .where((r) => state.isFavoriteRestaurant(r.id))
        .toList();
    final dishes = Catalog.items
        .where((i) => state.isFavoriteDish(i.id))
        .toList();
    final isEmpty = restaurants.isEmpty && dishes.isEmpty;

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
            Text(
              t('account.favorites'),
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: KimchiColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              isEmpty
                  ? t('account.emptyFavoritesHint')
                  : t('account.favoritesSubtitle'),
              style: const TextStyle(fontSize: 12, color: KimchiColors.inkSoft),
            ),
            const SizedBox(height: 20),
            if (isEmpty)
              EmptyState(
                icon: LucideIcons.heart,
                title: t('account.emptyFavorites'),
                hint: t('account.emptyFavoritesHint'),
                action: PressScale(
                  onTap: () =>
                      context.read<AppState>().goToTab(AppState.tabHome),
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: KimchiColors.primary,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: KimchiShadows.card,
                    ),
                    child: Text(
                      t('account.emptyFavoritesCta'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: KimchiColors.ivory,
                      ),
                    ),
                  ),
                ),
              )
            else ...[
              if (restaurants.isNotEmpty) ...[
                Text(
                  '${t('account.favoriteRestaurants')} · ${restaurants.length}'
                      .toUpperCase(),
                  style: KimchiTheme.caption.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                for (final restaurant in restaurants)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _FavoriteRestaurantTile(restaurant: restaurant),
                  ),
              ],
              if (dishes.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  '${t('account.favoriteDishes')} · ${dishes.length}'
                      .toUpperCase(),
                  style: KimchiTheme.caption.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                for (final dish in dishes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _FavoriteDishTile(dish: dish),
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _FavoriteRestaurantTile extends StatelessWidget {
  const _FavoriteRestaurantTile({required this.restaurant});

  final RestaurantModel restaurant;

  @override
  Widget build(BuildContext context) {
    final photo = restaurant.photos.firstOrNull;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: KimchiColors.surface,
        borderRadius: BorderRadius.circular(KimchiRadius.x2l),
        border: Border.all(color: KimchiColors.sandStrong),
        boxShadow: KimchiShadows.card,
      ),
      child: Row(
        children: [
          Expanded(
            child: PressScale(
              onTap: () => pushInShell(
                context,
                RestaurantScreen(restaurantId: restaurant.id),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(KimchiRadius.x2l),
                    child: SizedBox(
                      width: 64,
                      height: 64,
                      child: photo != null
                          ? Image.asset(photo, fit: BoxFit.cover)
                          : const ColoredBox(
                              color: KimchiColors.sand,
                              child: Icon(
                                LucideIcons.heart,
                                size: 20,
                                color: KimchiColors.primary,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          restaurant.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: KimchiColors.ink,
                          ),
                        ),
                        Text(
                          '${t('client.card.partenaire')} · ${t('client.cart.seeMenu')}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: KimchiColors.inkSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          FavoriteButton(
            restaurantId: restaurant.id,
            variant: FavoriteVariant.ghost,
          ),
        ],
      ),
    );
  }
}

class _FavoriteDishTile extends StatelessWidget {
  const _FavoriteDishTile({required this.dish});

  final MenuItemModel dish;

  @override
  Widget build(BuildContext context) {
    final restaurant = Catalog.restaurantById(dish.restaurantId);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: KimchiColors.surface,
        borderRadius: BorderRadius.circular(KimchiRadius.x2l),
        border: Border.all(color: KimchiColors.sandStrong),
        boxShadow: KimchiShadows.card,
      ),
      child: Row(
        children: [
          Expanded(
            child: PressScale(
              onTap: () => openItemPage(context, dish.id),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(KimchiRadius.x2l),
                    child: SizedBox(
                      width: 64,
                      height: 64,
                      child: dish.photoAsset != null
                          ? Image.asset(dish.photoAsset!, fit: BoxFit.cover)
                          : const ColoredBox(
                              color: KimchiColors.sand,
                              child: Icon(
                                LucideIcons.utensilsCrossed,
                                color: KimchiColors.inkSoft,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          dish.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: KimchiColors.ink,
                          ),
                        ),
                        Text(
                          restaurant?.name ?? '',
                          style: const TextStyle(
                            fontSize: 12,
                            color: KimchiColors.inkSoft,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          formatXof(dish.priceXof),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: KimchiColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          FavoriteButton(dishId: dish.id, variant: FavoriteVariant.ghost),
        ],
      ),
    );
  }
}
