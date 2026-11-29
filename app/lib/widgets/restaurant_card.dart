import 'package:flutter/material.dart';
import '../core/theme/kimchi_icons.dart';

import '../core/i18n/i18n.dart';
import '../core/models/models.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/money.dart';
import '../features/restaurant/restaurant_screen.dart';
import 'empty_state.dart';
import 'press_scale.dart';

/// Carte restaurant — image 100 % pure en haut (hauteur fixe 150, pleine
/// largeur, aucun badge ni bouton superposé), toutes les informations dans
/// le bloc blanc inférieur (padding 12) : ligne 1 nom + puce Ouvert/Fermé
/// réelle (sans coeur — le favori se gère depuis la fiche restaurant),
/// ligne 2 note (si réelle) • temps de préparation,
/// ligne 3 livraison • commande minimum. Carte entière tapable (PressScale).
///
/// Honnêteté : pas de note inventée — l'étoile n'apparaît que si une note
/// réelle est passée (`rating`) ; le catalogue ne contient aucune donnée
/// d'avis. « Fermé » reste affiché honnêtement, jamais de faux « Ouvert ».
class RestaurantCardView extends StatelessWidget {
  const RestaurantCardView({
    super.key,
    required this.restaurant,
    this.layout = RestaurantCardLayout.vertical,
    this.rating,
  });

  final RestaurantModel restaurant;
  final RestaurantCardLayout layout;

  /// Note réelle (ex : « 4.8 »). Null -> pas d'étoile : le catalogue ne
  /// contient aucune donnée d'avis, on n'en invente jamais.
  final String? rating;

  bool get _horizontal => layout == RestaurantCardLayout.horizontal;

  void _open(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RestaurantScreen(restaurantId: restaurant.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final openNow = restaurant.openNow(DateTime.now());
    final photo = restaurant.photos.isNotEmpty ? restaurant.photos.first : null;
    final rating = this.rating;
    final fees =
        '${t('client.card.deliveryFrom')}'
        ' • '
        "${t('client.card.minOrder', {'xof': formatXof(restaurant.minOrderXof)})}";

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = _horizontal
            ? (constraints.maxWidth.isFinite && constraints.maxWidth > 0
                      ? constraints.maxWidth
                      : 340.0)
                  .clamp(280.0, 380.0)
            : double.infinity;
        return PressScale(
          scale: 0.98,
          onTap: () => _open(context),
          child: Container(
            width: cardWidth,
            decoration: BoxDecoration(
              color: KimchiColors.surface,
              borderRadius: BorderRadius.circular(KimchiRadius.xl),
              border: Border.all(color: KimchiColors.sandStrong),
              boxShadow: KimchiShadows.card,
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                // 1. Image pleine largeur, 100 % pure — aucun overlay.
                SizedBox(
                  height: 148,
                  child: photo != null
                      ? Image.asset(
                          photo,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const _PhotoPlaceholder(),
                        )
                      : const _PhotoPlaceholder(),
                ),

                // 2. Bloc blanc informatif — padding horizontal 12, vertical 10.
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Ligne 1 : nom + puce Ouvert/Fermé.
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              restaurant.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: KimchiTheme.cardTitle.copyWith(
                                fontSize: 15,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OpenChip(openNow: openNow),
                        ],
                      ),
                      const SizedBox(height: 6),

                      // Ligne 2 : note réelle (si fournie) • préparation avec icône.
                      Row(
                        children: [
                          if (rating != null) ...[
                            const Icon(
                              LucideIcons.star,
                              size: 16,
                              color: _starColor,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              rating,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                height: 1.2,
                                color: KimchiColors.ink,
                              ),
                            ),
                            const Text(
                              ' • ',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                height: 1.2,
                                color: KimchiColors.inkSoft,
                              ),
                            ),
                          ],
                          const Icon(
                            LucideIcons.clock,
                            size: 13,
                            color: KimchiColors.inkSoft,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            t('client.card.prep', {
                              'min': restaurant.prepTimeMin,
                            }),
                            style: KimchiTheme.cardSubtitle.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),

                      // Ligne 3 : livraison • commande minimum.
                      Text(
                        fees,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KimchiTheme.cardSubtitle,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

enum RestaurantCardLayout { vertical, horizontal }

class _PhotoPlaceholder extends StatelessWidget {
  const _PhotoPlaceholder();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: KimchiColors.sand,
      child: Center(
        child: Text(
          t('client.card.mediaPlaceholder'),
          style: KimchiTheme.caption,
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

/// Or étoile — référence #FFB800 (aucune note n'existe encore dans le
/// catalogue ; couleur locale en attendant un token dédié le jour où les
/// avis arrivent).
const _starColor = Color(0xFFFFB800);

/// Puce Ouvert/Fermé — pilule soignée avec indicateur lumineux :
/// vert succès sur fond teinté avec point émeraude, sable et gris si fermé.
/// Statut réel des horaires, jamais de faux état.
/// Publique pour réutilisation (bannière statut du tunnel de confirmation).
class OpenChip extends StatelessWidget {
  const OpenChip({super.key, required this.openNow});

  final bool openNow;

  @override
  Widget build(BuildContext context) {
    final color = openNow ? KimchiColors.success : KimchiColors.inkSoft;
    final dotColor = openNow ? KimchiColors.success : KimchiColors.inkSoft;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: openNow
            ? KimchiColors.success.withValues(alpha: 0.10)
            : KimchiColors.sand,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            t(openNow ? 'client.card.open' : 'client.card.closed'),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Zone vide honnete — `EmptyZone` du web.
class EmptyZone extends StatelessWidget {
  const EmptyZone({super.key});

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: LucideIcons.store,
      title: t('client.home.emptyZone'),
      hint: t('client.home.emptyZoneHint'),
    );
  }
}
