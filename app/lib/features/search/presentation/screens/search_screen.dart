import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/kimchi_icons.dart';

import '../../../../app/item_routes.dart';
import '../../../../app/navigation.dart';
import '../../../catalog/presentation/bloc/search_bloc.dart';
import '../../../catalog/presentation/bloc/search_event.dart';
import '../../../catalog/presentation/bloc/search_state.dart';
import '../../../catalog/presentation/catalog_ui.dart';
import '../../../../core/data/menu_browse.dart';
import '../../../../core/i18n/i18n.dart';
import '../../../../core/layout/kimchi_layout.dart';
import '../../../../core/models/models.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../widgets/category_icon.dart';
import '../../../../widgets/empty_state.dart';
import '../../../../widgets/favorite_button.dart';
import '../../../../widgets/press_scale.dart';
import '../../../../widgets/restaurant_card.dart';
import '../../../../widgets/stagger.dart';
import '../../../categories/presentation/screens/category_screen.dart';

/// Recherche — portage de `search/page.tsx` : recherche zone-scoped restaurants
/// + plats. Requete vide → pills de types specifiques (jamais Plats/Boissons
/// generiques) vers les pages categorie ; aucun resultat → empty state.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  String _query = '';
  bool _openOnly = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final zoneId = currentZoneId();
    final bloc = context.read<SearchBloc>();
    if (bloc.state.zoneId != zoneId) {
      bloc.add(SearchZoneSelected(zoneId));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final search = context.watch<SearchBloc>().state;
    final zoneRestaurants = restaurantsToUi(search.restaurants);
    final listedRestaurants = _openOnly
        ? zoneRestaurants.where((r) => r.openNow(DateTime.now())).toList()
        : zoneRestaurants;
    final allItems = search.items.map(itemToUi).toList();
    final q = _query.trim().toLowerCase();
    final hasQuery = q.isNotEmpty;

    final matchedRestaurants = hasQuery
        ? zoneRestaurants
              .where((r) => r.name.toLowerCase().contains(q))
              .where((r) => !_openOnly || r.openNow(DateTime.now()))
              .toList()
        : <RestaurantModel>[];
    final matchedItems = hasQuery
        ? allItems
              .where(
                (i) =>
                    zoneRestaurants.any((r) => r.id == i.restaurantId) &&
                    (i.name.toLowerCase().contains(q) ||
                        i.description.toLowerCase().contains(q)),
              )
              .toList()
        : <MenuItemModel>[];
    final noResults =
        hasQuery && matchedRestaurants.isEmpty && matchedItems.isEmpty;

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
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    onChanged: (v) {
                      setState(() => _query = v);
                      context.read<SearchBloc>().add(SearchChanged(v));
                    },
                    style: const TextStyle(
                      fontSize: 14,
                      color: KimchiColors.ink,
                    ),
                    decoration: InputDecoration(
                      hintText: t('client.search.label'),
                      hintStyle: const TextStyle(
                        fontSize: 13,
                        color: KimchiColors.inkSoft,
                      ),
                      prefixIcon: const Icon(
                        LucideIcons.search,
                        size: 20,
                        color: KimchiColors.inkSoft,
                      ),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(
                                LucideIcons.x,
                                size: 18,
                                color: KimchiColors.inkSoft,
                              ),
                              onPressed: () {
                                _controller.clear();
                                setState(() => _query = '');
                                context.read<SearchBloc>().add(
                                  const SearchChanged(''),
                                );
                              },
                            ),
                      filled: true,
                      fillColor: KimchiColors.surface,
                      contentPadding: EdgeInsets.zero,
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(999),
                        borderSide: const BorderSide(
                          color: KimchiColors.sandStrong,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(999),
                        borderSide: const BorderSide(
                          color: KimchiColors.primary,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                _OpenFilterButton(
                  active: _openOnly,
                  onTap: () => setState(() => _openOnly = !_openOnly),
                ),
              ],
            ),
            const SizedBox(height: 20),

            if (search.status == SearchStatus.loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: CircularProgressIndicator(color: KimchiColors.primary),
                ),
              ),
            if (search.status == SearchStatus.failure)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: EmptyState(
                  icon: LucideIcons.alertCircle,
                  title: t('auth.errors.network'),
                  action: TextButton(
                    onPressed: () =>
                        context.read<SearchBloc>().add(const SearchRefreshed()),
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

            if (!hasQuery) ...[
              Text(t('client.search.browseAll'), style: KimchiTheme.h2),
              const SizedBox(height: 12),
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: searchBrowseChips.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final chip = searchBrowseChips[index];
                    return _BrowsePill(
                      label: chip.label,
                      onTap: () => pushInShell(
                        context,
                        CategoryScreen(slug: chip.slug, initialSub: chip.sub),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
              if (zoneRestaurants.isEmpty)
                const EmptyZone()
              else ...[
                Text(t('client.search.nearbyPopular'), style: KimchiTheme.h2),
                const SizedBox(height: 12),
                for (final restaurant in listedRestaurants.take(4))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: RestaurantCardView(restaurant: restaurant),
                  ),
              ],
            ] else if (noResults) ...[
              EmptyState(
                icon: LucideIcons.searchX,
                title: t('client.search.noResults', {'q': _query.trim()}),
                action: TextButton(
                  onPressed: () {
                    _controller.clear();
                    setState(() => _query = '');
                  },
                  child: Text(
                    t('client.search.clear'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: KimchiColors.primary,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
            ] else ...[
              if (matchedRestaurants.isNotEmpty) ...[
                Text(
                  t('client.search.groupRestaurants'),
                  style: KimchiTheme.h2,
                ),
                const SizedBox(height: 12),
                for (final (i, restaurant) in matchedRestaurants.indexed)
                  Stagger(
                    index: i,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: RestaurantCardView(restaurant: restaurant),
                    ),
                  ),
              ],
              if (matchedItems.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(t('client.search.groupItems'), style: KimchiTheme.h2),
                const SizedBox(height: 12),
                for (final (i, item) in matchedItems.indexed)
                  Stagger(
                    index: i,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _SearchItemTile(item: item),
                    ),
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// Bouton filtre « Ouverts seulement » — toggle reel : restreint les
/// resultats et la liste de proximite aux restaurants ouverts maintenant
/// (statut reel `openNow`, jamais d'etat invente).
class _OpenFilterButton extends StatelessWidget {
  const _OpenFilterButton({required this.active, required this.onTap});

  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: active ? KimchiColors.primary : KimchiColors.surface,
          shape: BoxShape.circle,
          border: Border.all(
            color: active ? KimchiColors.primary : KimchiColors.sandStrong,
          ),
          boxShadow: KimchiShadows.card,
        ),
        child: Icon(
          active
              ? LucideIcons.slidersHorizontal
              : LucideIcons.slidersHorizontal,
          size: 20,
          color: active ? KimchiColors.ivory : KimchiColors.ink,
        ),
      ),
    );
  }
}

class _BrowsePill extends StatelessWidget {
  const _BrowsePill({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.only(right: 16, top: 5, bottom: 5, left: 5),
        decoration: BoxDecoration(
          color: KimchiColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: KimchiColors.sandStrong),
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: const BoxDecoration(
                color: KimchiColors.sand,
                shape: BoxShape.circle,
              ),
              child: Icon(
                categoryIcon(label),
                size: 14,
                color: KimchiColors.primary,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: KimchiColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchItemTile extends StatelessWidget {
  const _SearchItemTile({required this.item});

  final MenuItemModel item;

  @override
  Widget build(BuildContext context) {
    final names = <String, String>{
      for (final r in context.watch<SearchBloc>().state.restaurants)
        r.id: r.name,
    };
    return Container(
      padding: const EdgeInsets.all(14),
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
                item.id,
                restaurantId: item.restaurantId,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: KimchiColors.ink,
                    ),
                  ),
                  Text(
                    names[item.restaurantId] ?? '',
                    style: KimchiTheme.caption,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (!item.available)
            Container(
              margin: const EdgeInsets.only(right: 6),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: KimchiColors.sand,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                t('client.detail.unavailable'),
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: KimchiColors.inkSoft,
                ),
              ),
            ),
          Text(
            formatXof(item.priceXof),
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: KimchiColors.primary,
            ),
          ),
          const SizedBox(width: 8),
          FavoriteButton(dishId: item.id, variant: FavoriteVariant.ghost),
        ],
      ),
    );
  }
}
