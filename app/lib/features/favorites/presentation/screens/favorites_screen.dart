import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/detail_pages.dart';
import '../../../../app/item_routes.dart';
import '../../../../app/navigation.dart';
import '../../../../app/shell_cubit.dart';
import '../../../../core/data/catalog.dart';
import '../../../../core/i18n/i18n.dart';
import '../../../catalog/presentation/bloc/catalog_bloc.dart';
import '../../../catalog/presentation/catalog_ui.dart';
import '../../../../core/layout/kimchi_layout.dart';
import '../../../../core/models/models.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/kimchi_icons.dart';
import '../../../../core/utils/money.dart';
import '../../../../widgets/empty_state.dart';
import '../../../../widgets/favorite_button.dart';
import '../../../../widgets/press_scale.dart';
import '../bloc/favorites_bloc.dart';

/// Favoris — portage de `favoris/page.tsx` : restaurants et plats preferes.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  @override
  void initState() {
    super.initState();
    context.read<FavoritesBloc>().add(const FavoritesStarted());
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<FavoritesBloc>().state;
    final catalog = context.watch<CatalogBloc>().state;
    // Les favoris connectés contiennent des ObjectId : on les résout contre
    // le catalogue API, avec le catalogue de démo pour les favoris invités
    // déjà stockés localement. Sans cela la liste restait vide en production.
    final apiRestaurants = <String, RestaurantModel>{
      for (final r in restaurantsToUi(
        catalog.restaurants,
        zones: catalog.zones,
      ))
        r.id: r,
      for (final r in Catalog.restaurants) r.id: r,
    };
    final apiDishes = <String, MenuItemModel>{
      for (final item in catalog.items.map(itemToUi)) item.id: item,
      for (final item in Catalog.items) item.id: item,
    };
    final restaurants = state.restaurantIds
        .map((id) => apiRestaurants[id])
        .whereType<RestaurantModel>()
        .toList();
    final dishes = state.dishIds
        .map((id) => apiDishes[id])
        .whereType<MenuItemModel>()
        .toList();
    final isEmpty = restaurants.isEmpty && dishes.isEmpty;
    final loading =
        state.status == FavoritesStatus.initial ||
        state.status == FavoritesStatus.loading;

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
            if (loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 64),
                child: Center(
                  child: CircularProgressIndicator(color: KimchiColors.primary),
                ),
              )
            else if (state.failure != null && isEmpty)
              _FavoritesError(
                onRetry: () => context.read<FavoritesBloc>().add(
                  const FavoritesRefreshed(),
                ),
              )
            else ...[
              if (state.failure != null) ...[
                _FavoritesError(
                  onRetry: () => context.read<FavoritesBloc>().add(
                    const FavoritesRefreshed(),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (isEmpty)
                EmptyState(
                  icon: LucideIcons.heart,
                  title: t('account.emptyFavorites'),
                  hint: t('account.emptyFavoritesHint'),
                  action: PressScale(
                    onTap: () => openTab(context, ShellCubit.tabHome),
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
              onTap: () => pushInShell(context, restaurantPage(restaurant.id)),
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
              onTap: () => openItemPage(
                context,
                dish.id,
                restaurantId: dish.restaurantId,
              ),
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

/// Bandeau erreur + retry (F7) — même vocabulaire visuel que [EmptyState].
class _FavoritesError extends StatelessWidget {
  const _FavoritesError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      decoration: BoxDecoration(
        color: KimchiColors.surface,
        borderRadius: BorderRadius.circular(KimchiRadius.x3l),
        border: Border.all(
          color: KimchiColors.sandStrong,
          width: 1.4,
          style: BorderStyle.solid,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: KimchiColors.sand,
              borderRadius: BorderRadius.circular(KimchiRadius.x2l),
            ),
            child: const Icon(
              LucideIcons.alertCircle,
              size: 28,
              color: KimchiColors.primary,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            t('auth.errors.server'),
            textAlign: TextAlign.center,
            style: KimchiTheme.body.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          PressScale(
            onTap: onRetry,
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
                t('auth.retry'),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: KimchiColors.ivory,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
