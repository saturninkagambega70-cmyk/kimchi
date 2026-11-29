import 'package:flutter/material.dart';
import '../core/theme/kimchi_icons.dart';

import '../core/i18n/i18n.dart';
import '../core/theme/app_theme.dart';
import 'add_to_cart_button.dart';
import 'favorite_button.dart';
import 'press_scale.dart';

/// Carte plat / commande — anatomie Uber Eats (reference exacte du rail
/// « Commander a nouveau ») : photo carree collee au bord gauche sur toute
/// la hauteur, titre + badge de note circulaire tout a droite en haut,
/// sous-titre gris au milieu, prix ou offre en couleur d'accent avec icone
/// tag en bas. Hauteur compacte 90, carte entiere tapable (PressScale —
/// convention app, pas de ripple).
///
/// Honnetete (meme regle que RestaurantCardView) : le badge de note
/// n'apparait que si une note reelle est fournie — le catalogue ne
/// contient aucune donnee d'avis, on n'en invente jamais.
class DishCard extends StatelessWidget {
  const DishCard({
    super.key,
    required this.photoAsset,
    required this.title,
    required this.subtitle,
    required this.priceLabel,
    required this.onTap,
    this.dishId,
    this.onQuickAdd,
    this.rating,
    this.available = true,
    this.width = 280,
  });

  /// Chemin asset de la photo (ex: `assets/photos/riz-gras.jpg`).
  /// Null -> placeholder media honnete (`client.card.mediaPlaceholder`).
  final String? photoAsset;

  /// Ligne 1 — nom du plat ou du restaurant.
  final String title;

  /// Ligne 2 — details gris (ex: « Chez Awa • Il y a 2 jours »).
  final String subtitle;

  /// Ligne 3 — prix ou offre en accent (ex: « 2 500 FCFA », promo).
  final String priceLabel;

  /// Identifiant du plat pour le bouton favori / like.
  /// Null -> pas de bouton favori.
  final String? dishId;

  /// Note du badge circulaire (ex: « 4.8 »). Null -> pas de badge :
  /// aucune donnee d'avis n'existe aujourd'hui dans le catalogue.
  final String? rating;

  /// Largeur de la carte — 280 par defaut (rail horizontal, comme le web).
  final double width;

  /// Action du tap sur la carte entiere.
  final VoidCallback onTap;

  /// Ajout rapide au panier (bouton +). Null -> pas de bouton.
  final VoidCallback? onQuickAdd;

  /// Un plat indisponible garde son prix mais porte un badge « Épuisé » lisible.
  final bool available;

  @override
  Widget build(BuildContext context) {
    final rating = this.rating;
    return PressScale(
      scale: 0.98,
      onTap: onTap,
      child: Container(
        width: width,
        height: 90,
        decoration: BoxDecoration(
          color: KimchiColors.surface,
          borderRadius: BorderRadius.circular(KimchiRadius.md),
          border: Border.all(color: KimchiColors.sandStrong),
          boxShadow: KimchiShadows.card,
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Photo carree collee a gauche — toute la hauteur, sans marge.
            SizedBox(
              width: 90,
              child: photoAsset != null
                  ? Image.asset(
                      photoAsset!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const _PhotoPlaceholder(),
                    )
                  : const _PhotoPlaceholder(),
            ),

            // 2. Contenu a droite — infos plat a gauche + actions a droite (coeur en haut, + en bas).
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12.0,
                  vertical: 8.0,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Ligne 1 : titre + badge de note circulaire.
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: KimchiTheme.cardTitle,
                                ),
                              ),
                              if (rating != null) ...[
                                const SizedBox(width: 8),
                                _RatingBadge(rating: rating),
                              ],
                            ],
                          ),

                          // Ligne 2 : sous-titre gris.
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: KimchiTheme.cardSubtitle,
                          ),

                          // Ligne 3 : prix / offre en accent + icone tag.
                          Row(
                            children: [
                              const Icon(
                                LucideIcons.tag,
                                size: 14,
                                color: KimchiColors.primary,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  priceLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: KimchiTheme.priceSmall,
                                ),
                              ),
                              if (!available)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: KimchiColors.closedChipBg,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    t('client.item.unavailable'),
                                    style: KimchiTheme.badge.copyWith(
                                      fontSize: 10,
                                      color: KimchiColors.closedChipFg,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (dishId != null || onQuickAdd != null) ...[
                      const SizedBox(width: 8),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (dishId != null)
                            FavoriteButton(
                              dishId: dishId,
                              variant: FavoriteVariant.ghost,
                            )
                          else
                            const SizedBox(width: 28, height: 28),
                          if (onQuickAdd != null && available)
                            AddToCartButton.icon(onTap: onQuickAdd!)
                          else
                            const SizedBox(width: 28, height: 28),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Badge de note circulaire — pilule sable, rayon 999.
class _RatingBadge extends StatelessWidget {
  const _RatingBadge({required this.rating});

  final String rating;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: KimchiColors.sand,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(rating, style: KimchiTheme.badge),
    );
  }
}

/// Placeholder media honnete quand la photo manque — parite avec le
/// `_PhotoPlaceholder` du RestaurantCardView.
class _PhotoPlaceholder extends StatelessWidget {
  const _PhotoPlaceholder();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: KimchiColors.sand,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            t('client.card.mediaPlaceholder'),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: KimchiTheme.caption,
          ),
        ),
      ),
    );
  }
}
