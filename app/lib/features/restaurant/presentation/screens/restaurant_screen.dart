import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/kimchi_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../catalog/presentation/catalog_ui.dart';
import '../bloc/restaurant_bloc.dart';
import '../../../../core/i18n/i18n.dart';
import '../../../../core/models/models.dart';
import '../../../../app/navigation.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../bloc/review_cubit.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../widgets/category_icon.dart';
import '../../../../widgets/dish_list_item.dart';
import '../../../../widgets/empty_state.dart';
import '../../../../widgets/favorite_button.dart';
import '../../../../widgets/press_scale.dart';
import '../../../../core/utils/dates.dart';

/// Fiche restaurant — portage de `restaurants/[id]/page.tsx` + `menu-tabs.tsx` :
/// hero photo immersif avec badges flottants, bouton retour en verre, bandeau
/// d'infos cles compact, onglets de menu avec recherche integree et cartes de
/// plats genereuses (photo 88 px, ajout direct au panier).
class RestaurantScreen extends StatefulWidget {
  const RestaurantScreen({super.key, required this.restaurantId});

  final String restaurantId;

  @override
  State<RestaurantScreen> createState() => _RestaurantScreenState();
}

class _RestaurantScreenState extends State<RestaurantScreen> {
  String _searchQuery = '';
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final blocState = context.watch<RestaurantBloc>().state;
    if (blocState.status == RestaurantStatus.loading ||
        blocState.status == RestaurantStatus.initial) {
      return const Scaffold(
        backgroundColor: KimchiColors.ivory,
        body: Center(
          child: CircularProgressIndicator(color: KimchiColors.primary),
        ),
      );
    }
    if (blocState.status == RestaurantStatus.failure ||
        blocState.detail == null) {
      return Scaffold(
        backgroundColor: KimchiColors.ivory,
        body: Center(
          child: EmptyState(
            icon: LucideIcons.store,
            title: t('client.detail.notFound'),
            action: TextButton(
              onPressed: () =>
                  context.read<RestaurantBloc>().add(RestaurantRefreshed()),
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
      );
    }

    final detail = blocState.detail!;
    final restaurant = restaurantToUi(detail.restaurant);
    final zoneId = currentZoneId();
    final covered = restaurant.zoneId == zoneId;
    if (!covered) {
      return Scaffold(
        backgroundColor: KimchiColors.ivory,
        body: Center(
          child: EmptyState(
            icon: LucideIcons.mapPin,
            title: t('client.detail.notInZone'),
          ),
        ),
      );
    }

    final categories = detail.categories.map(categoryToUi).toList();
    final items = detail.items.map(itemToUi).toList();
    // `openNow` est calculé par l'API — aucun statut inventé côté app.
    final openNow = detail.restaurant.openNow;
    final zoneName = t('client.zones.$zoneId');
    final activeCategory =
        blocState.activeCategoryId ?? categories.firstOrNull?.id;

    return Scaffold(
      backgroundColor: KimchiColors.ivory,
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Bannière image épurée (200px, sans badges) ────────────────
            Stack(
              children: [
                SizedBox(
                  height: 200,
                  width: double.infinity,
                  child: Image.asset(
                    restaurant.photos.firstOrNull ??
                        'assets/photos/chez-awa.jpg',
                    fit: BoxFit.cover,
                  ),
                ),
                Positioned.fill(
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x4D000000),
                          Colors.transparent,
                          Color(0x99000000),
                        ],
                      ),
                    ),
                  ),
                ),
                // Bouton retour en verre depoli.
                Positioned(
                  top: 16,
                  left: 16,
                  child: _GlassBackButton(
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                ),
                // Favori restaurant : l'ObjectId de la fiche API est envoyé
                // à POST /favorites (jamais un id du catalogue de démo).
                Positioned(
                  top: 16,
                  right: 16,
                  child: FavoriteButton(
                    restaurantId: detail.restaurant.id,
                    variant: FavoriteVariant.filled,
                  ),
                ),
              ],
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Titre + badges de statut ─────────────────────────────
                  Text(
                    restaurant.name,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: KimchiColors.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _StatusChip(open: openNow),
                      _PartnerChip(),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Banniere si ferme.
                  if (!openNow)
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: KimchiColors.accent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(KimchiRadius.x2l),
                        border: Border.all(
                          color: KimchiColors.accent.withValues(alpha: 0.40),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            LucideIcons.clock,
                            size: 16,
                            color: KimchiColors.accent,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              t('client.detail.closedBanner', {
                                'hours': _hoursRange(restaurant),
                              }),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: KimchiColors.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // ── Bandeau d'infos cles compact ─────────────────────────
                  _InfoBand(restaurant: restaurant, zoneName: zoneName),
                  const SizedBox(height: 12),

                  // ── Téléphone (si renseigné) ─────────────────────────────
                  if (restaurant.phoneE164 != null) ...[
                    _PhoneSection(phone: restaurant.phoneE164!),
                    const SizedBox(height: 12),
                  ],
                  const SizedBox(height: 4),

                  // ── Menu (onglets + recherche + plats) ───────────────────
                  if (items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 48),
                      child: Text(
                        t('client.detail.emptyMenu'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 14,
                          color: KimchiColors.inkSoft,
                        ),
                      ),
                    )
                  else
                    _MenuTabs(
                      categories: categories,
                      items: items,
                      restaurantId: detail.restaurant.id,
                      activeCategoryId: activeCategory,
                      searchQuery: _searchQuery,
                      searchController: _searchController,
                      onSelectCategory: (id) => context
                          .read<RestaurantBloc>()
                          .add(MenuCategorySelected(id)),
                      onSearchChanged: (q) => setState(() => _searchQuery = q),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Carte de section info pliable — titre + icône + chevron, contenu déplié.
/// Bottom-sheet de notation — 5 étoiles + commentaire 280 car.
class _RateSheet extends StatefulWidget {
  const _RateSheet({required this.restaurantId});

  final String restaurantId;

  @override
  State<_RateSheet> createState() => _RateSheetState();
}

class _RateSheetState extends State<_RateSheet> {
  int _stars = 5;
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t('client.detail.rateTitle'), style: KimchiTheme.h2),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                PressScale(
                  onTap: () => setState(() => _stars = i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Opacity(
                      opacity: i <= _stars ? 1 : 0.35,
                      child: const Icon(
                        LucideIcons.star,
                        size: 32,
                        color: KimchiColors.primary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            maxLength: 280,
            maxLines: 3,
            style: const TextStyle(fontSize: 14, color: KimchiColors.ink),
            decoration: InputDecoration(
              hintText: t('client.detail.rateHint'),
              hintStyle: const TextStyle(
                fontSize: 13,
                color: KimchiColors.inkSoft,
              ),
              filled: true,
              fillColor: KimchiColors.sand,
              contentPadding: const EdgeInsets.all(12),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(KimchiRadius.lg),
                borderSide: const BorderSide(color: KimchiColors.sandStrong),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(KimchiRadius.lg),
                borderSide: const BorderSide(color: KimchiColors.primary),
              ),
            ),
          ),
          PressScale(
            onTap: () {
              final user = context.read<AuthBloc>().state.user;
              if (user != null) {
                context.read<ReviewCubit>().rate(
                  widget.restaurantId,
                  accountKey: user.id,
                  stars: _stars,
                  comment: _controller.text,
                );
              }
              Navigator.of(context).maybePop();
            },
            child: Container(
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: KimchiColors.primary,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                t('client.detail.rateSubmit'),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: KimchiColors.surface,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Téléphone — masquée si absent (jamais de numéro inventé), tap → `tel:`.
class _PhoneSection extends StatelessWidget {
  const _PhoneSection({required this.phone});

  final String phone;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: KimchiColors.surface,
        borderRadius: BorderRadius.circular(KimchiRadius.lg),
        border: Border.all(color: KimchiColors.sandStrong),
        boxShadow: KimchiShadows.card,
      ),
      child: PressScale(
        onTap: () => launchUrl(Uri(scheme: 'tel', path: phone)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const Icon(
                LucideIcons.phone,
                size: 18,
                color: KimchiColors.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('client.detail.phoneSection'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: KimchiColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      phone,
                      style: const TextStyle(
                        fontSize: 12,
                        color: KimchiColors.inkSoft,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                LucideIcons.chevronRight,
                size: 20,
                color: KimchiColors.inkSoft,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bouton retour en verre depoli — surface/90 + blur, comme le web.
class _GlassBackButton extends StatelessWidget {
  const _GlassBackButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: KimchiColors.surface.withValues(alpha: 0.90),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.40)),
          boxShadow: KimchiShadows.card,
        ),
        child: const Icon(
          LucideIcons.chevronLeft,
          size: 22,
          color: KimchiColors.ink,
        ),
      ),
    );
  }
}

/// Chip statut — pastel vert si ouvert, pastel rouge si fermé, dot fixe.
String _hoursRange(RestaurantModel restaurant) {
  String hour(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  return '${hour(restaurant.openHourMinutes)}'
      '${t('client.detail.hoursSeparator')}'
      '${hour(restaurant.closeHourMinutes)}';
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.open});

  final bool open;

  @override
  Widget build(BuildContext context) {
    final bg = open ? KimchiColors.openChipBg : KimchiColors.closedChipBg;
    final fg = open ? KimchiColors.openChipFg : KimchiColors.closedChipFg;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(shape: BoxShape.circle, color: fg),
          ),
          const SizedBox(width: 6),
          Text(
            t(open ? 'client.card.open' : 'client.card.closed'),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// Chip partenaire — neutre chic, icône vérifié primary.
class _PartnerChip extends StatelessWidget {
  const _PartnerChip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: KimchiColors.sand,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            LucideIcons.badgeCheck,
            size: 14,
            color: KimchiColors.primary,
          ),
          const SizedBox(width: 4),
          Text(
            t('client.card.partenaire'),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: KimchiColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// Carte synthétique 3 colonnes : Livraison, Prépa., Cmd min. — séparateurs
/// fins, fond blanc, radius 16. Les horaires n'y figurent plus (bannière
/// fermé dédiée quand pertinent).
/// Carte d'infos intégrée — ligne 1 : Livraison / Prépa. / Cmd min. ;
/// ligne 2 : Localisation (zone, statique) + Avis (moyenne, tap = déplié
/// avis + notation en place). Une seule carte, pas de sections séparées.
class _InfoBand extends StatefulWidget {
  const _InfoBand({required this.restaurant, required this.zoneName});

  final RestaurantModel restaurant;
  final String zoneName;

  @override
  State<_InfoBand> createState() => _InfoBandState();
}

class _InfoBandState extends State<_InfoBand> {
  bool _reviewsOpen = false;

  void _openRateSheet() {
    if (context.read<AuthBloc>().state.isGuest) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: KimchiColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _RateSheet(restaurantId: widget.restaurant.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isGuest = context.watch<AuthBloc>().state.isGuest;
    final reviewsState = context.watch<ReviewCubit>().state;
    final restaurant = widget.restaurant;
    final reviews = reviewsState.reviewsOf(restaurant.id);
    final avg = reviewsState.averageStars(restaurant.id);
    final avisValue = avg == null
        ? '—'
        : '${formatDecimal(avg, decimalDigits: 1)} · ${reviews.length}';
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: KimchiColors.surface,
        borderRadius: BorderRadius.circular(KimchiRadius.lg),
        border: Border.all(color: KimchiColors.sandStrong),
        boxShadow: KimchiShadows.card,
      ),
      child: Column(
        children: [
          IntrinsicHeight(
            child: Row(
              children: [
                _InfoCell(
                  icon: LucideIcons.bike,
                  label: t('client.detail.delivery'),
                  value: formatXof(1000),
                  showDivider: false,
                ),
                _InfoCell(
                  icon: LucideIcons.clock,
                  label: t('client.detail.prep'),
                  value: '~${restaurant.prepTimeMin} min',
                ),
                _InfoCell(
                  icon: LucideIcons.shoppingBag,
                  label: t('client.detail.minOrder'),
                  value: formatXof(restaurant.minOrderXof),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Divider(height: 20, color: KimchiColors.sandStrong),
          ),
          IntrinsicHeight(
            child: Row(
              children: [
                _InfoCell(
                  icon: LucideIcons.mapPin,
                  label: t('client.detail.locationSection'),
                  value: restaurant.pickupEnabled
                      ? '${widget.zoneName} · ${t('client.confirm.pickupTitle')}'
                      : widget.zoneName,
                  showDivider: false,
                ),
                _InfoCell(
                  icon: LucideIcons.star,
                  label: t('client.detail.reviewsSection'),
                  value: avisValue,
                  onTap: () => setState(() => _reviewsOpen = !_reviewsOpen),
                ),
              ],
            ),
          ),
          if (_reviewsOpen) ...[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Divider(height: 20, color: KimchiColors.sandStrong),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (reviews.isEmpty)
                    Text(
                      t('client.detail.noReviews'),
                      style: KimchiTheme.caption,
                    )
                  else
                    for (final r in reviews)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                for (var i = 1; i <= 5; i++)
                                  Opacity(
                                    opacity: i <= r.stars ? 1 : 0.35,
                                    child: const Icon(
                                      LucideIcons.star,
                                      size: 14,
                                      color: KimchiColors.primary,
                                    ),
                                  ),
                                const SizedBox(width: 8),
                                Text(
                                  '${r.at.day}/${r.at.month}/${r.at.year}',
                                  style: KimchiTheme.caption,
                                ),
                              ],
                            ),
                            if (r.comment.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                r.comment,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: KimchiColors.ink,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                  const SizedBox(height: 4),
                  if (isGuest)
                    Text(
                      t('client.detail.signInToRate'),
                      style: const TextStyle(
                        fontSize: 12,
                        color: KimchiColors.inkSoft,
                      ),
                    )
                  else
                    PressScale(
                      onTap: _openRateSheet,
                      child: Container(
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: KimchiColors.primary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          t('client.detail.rateCta'),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: KimchiColors.surface,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoCell extends StatelessWidget {
  const _InfoCell({
    required this.icon,
    required this.label,
    required this.value,
    this.showDivider = true,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool showDivider;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      decoration: BoxDecoration(
        border: showDivider
            ? const Border(left: BorderSide(color: KimchiColors.sandStrong))
            : null,
      ),
      child: Column(
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: KimchiColors.primary),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: KimchiColors.inkSoft,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: KimchiColors.ink,
            ),
          ),
        ],
      ),
    );
    final onTap = this.onTap;
    return Expanded(
      child: onTap == null ? content : PressScale(onTap: onTap, child: content),
    );
  }
}

/// MenuTabs — onglets de categories avec compteurs, recherche rapide et cartes
/// de plats (portage de `menu-tabs.tsx`).
class _MenuTabs extends StatelessWidget {
  const _MenuTabs({
    required this.categories,
    required this.items,
    required this.restaurantId,
    required this.activeCategoryId,
    required this.searchQuery,
    required this.searchController,
    required this.onSelectCategory,
    required this.onSearchChanged,
  });

  final List<MenuCategoryModel> categories;
  final List<MenuItemModel> items;
  final String restaurantId;
  final String? activeCategoryId;
  final String searchQuery;
  final TextEditingController searchController;
  final void Function(String?) onSelectCategory;
  final ValueChanged<String> onSearchChanged;

  List<MenuItemModel> get filtered {
    final q = searchQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      return items
          .where(
            (it) =>
                it.name.toLowerCase().contains(q) ||
                it.description.toLowerCase().contains(q),
          )
          .toList();
    }
    if (activeCategoryId != null) {
      return items.where((it) => it.categoryId == activeCategoryId).toList();
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final shown = filtered;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Recherche rapide integree au menu.
        SizedBox(
          height: 44,
          child: TextField(
            controller: searchController,
            onChanged: onSearchChanged,
            style: const TextStyle(fontSize: 14, color: KimchiColors.ink),
            decoration: InputDecoration(
              hintText: t('client.search.label'),
              hintStyle: const TextStyle(
                fontSize: 13,
                color: KimchiColors.inkSoft,
              ),
              prefixIcon: const Icon(
                LucideIcons.search,
                size: 18,
                color: KimchiColors.inkSoft,
              ),
              suffixIcon: searchQuery.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(
                        LucideIcons.x,
                        size: 16,
                        color: KimchiColors.inkSoft,
                      ),
                      onPressed: () {
                        searchController.clear();
                        onSearchChanged('');
                      },
                    ),
              filled: true,
              fillColor: KimchiColors.surface,
              contentPadding: EdgeInsets.zero,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: const BorderSide(color: KimchiColors.sandStrong),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: const BorderSide(color: KimchiColors.primary),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Onglets categories — pilules avec icone et compteur.
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final category = categories[index];
              final selected = category.id == activeCategoryId;
              final count = items
                  .where((it) => it.categoryId == category.id)
                  .length;
              return _CategoryPill(
                category: category,
                count: count,
                selected: selected,
                onTap: () => onSelectCategory(selected ? null : category.id),
              );
            },
          ),
        ),
        const SizedBox(height: 12),

        // Cartes plats.
        for (final item in shown)
          DishListItem(
            item: item,
            restaurantId: restaurantId,
            fromRestaurant: true,
          ),

        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 48),
            child: Column(
              children: [
                const Icon(
                  LucideIcons.utensilsCrossed,
                  size: 32,
                  color: KimchiColors.inkSoft,
                ),
                const SizedBox(height: 8),
                Text(
                  t('client.detail.searchEmptyTitle'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: KimchiColors.inkSoft,
                  ),
                ),
                Text(
                  t('client.detail.searchEmptyHint'),
                  style: TextStyle(
                    fontSize: 12,
                    color: KimchiColors.inkSoft.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _CategoryPill extends StatelessWidget {
  const _CategoryPill({
    required this.category,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final MenuCategoryModel category;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? KimchiColors.ink : KimchiColors.inkSoft;
    return PressScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: selected ? KimchiColors.sand : KimchiColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: KimchiColors.sandStrong),
        ),
        child: Row(
          children: [
            Icon(
              categoryIcon(category.name),
              size: 14,
              color: KimchiColors.primary,
            ),
            const SizedBox(width: 6),
            Text(
              category.name,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: selected
                    ? KimchiColors.primary
                    : KimchiColors.sandStrong,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: selected ? KimchiColors.ivory : KimchiColors.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
