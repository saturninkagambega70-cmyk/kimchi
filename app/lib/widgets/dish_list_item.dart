import 'package:flutter/material.dart';
import '../core/theme/kimchi_icons.dart';

import '../app/item_routes.dart';
import '../core/i18n/i18n.dart';
import '../core/models/models.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/money.dart';
import 'add_to_cart_button.dart';
import 'favorite_button.dart';
import 'press_scale.dart';

/// Item de liste plat unifie — utilise dans la fiche restaurant, la page categorie
/// et les listes verticales.
///
/// Anatomie :
/// - Photo carree 88px a coins arrondis x2l a gauche (tap vers fiche plat).
/// - Titre (max 2 lignes, tap vers fiche plat) + bouton favori (coeur) en haut a droite.
/// - Sous-titre optionnel (ex: nom du restaurant) et description (max 1 ligne).
/// - Ligne basse : prix en accent terracotta + pilule d'ajout « Ajouter »
///   (ou badge « Épuisé » contrasté, hors opacité, si le plat est indisponible).
class DishListItem extends StatelessWidget {
  const DishListItem({
    super.key,
    required this.item,
    this.subtitle,
    this.restaurantId,
    this.fromRestaurant = false,
    this.onTap,
  });

  final MenuItemModel item;
  final String? subtitle;

  /// Propriétaire fourni par la carte (id API). `item.restaurantId` reste le
  /// défaut pour les listes legacy.
  final String? restaurantId;
  final bool fromRestaurant;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    void handleTap() {
      if (onTap != null) {
        onTap!();
      } else {
        openItemPage(
          context,
          item.id,
          restaurantId: restaurantId ?? item.restaurantId,
          fromRestaurant: fromRestaurant,
        );
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: KimchiColors.surface,
        borderRadius: BorderRadius.circular(KimchiRadius.xl),
        border: Border.all(color: KimchiColors.sandStrong),
        boxShadow: KimchiShadows.card,
      ),
      child: Stack(
        children: [
          // Le contenu est atténué, mais PAS le badge : sinon « Épuisé »
          // tombe sous le seuil de contraste (opacity 0.6 sur fond clair).
          Opacity(
            opacity: item.available ? 1.0 : 0.6,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Photo carree
                PressScale(
                  onTap: handleTap,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(KimchiRadius.lg),
                    child: SizedBox(
                      width: 84,
                      height: 84,
                      child: item.photoAsset != null
                          ? Image.asset(item.photoAsset!, fit: BoxFit.cover)
                          : const ColoredBox(
                              color: KimchiColors.sand,
                              child: Icon(
                                LucideIcons.utensilsCrossed,
                                color: KimchiColors.inkSoft,
                              ),
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // 2. Contenu textuel et actions
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: PressScale(
                              onTap: handleTap,
                              child: Text(
                                item.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: KimchiTheme.cardTitle,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          FavoriteButton(
                            dishId: item.id,
                            variant: FavoriteVariant.ghost,
                          ),
                        ],
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: KimchiTheme.caption.copyWith(
                            fontWeight: FontWeight.w600,
                            color: KimchiColors.ink,
                          ),
                        ),
                      ],
                      if (item.description.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          item.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: KimchiTheme.cardSubtitle,
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Flexible(
                            child: Text(
                              formatXof(item.priceXof),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: KimchiTheme.price,
                            ),
                          ),
                          const Spacer(),
                          if (item.available) AddToCartButton.pill(item: item),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (!item.available)
            Positioned(
              right: 12,
              bottom: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 3.5,
                ),
                decoration: BoxDecoration(
                  color: KimchiColors.closedChipBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  t('client.item.unavailable'),
                  style: KimchiTheme.badge.copyWith(
                    fontSize: 10.5,
                    color: KimchiColors.closedChipFg,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
