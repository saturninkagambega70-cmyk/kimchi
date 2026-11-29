import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/kimchi_icons.dart';

import '../../../../app/detail_pages.dart';
import '../../../../app/navigation.dart';
import '../../../../app/shell_cubit.dart';
import '../../../../core/data/catalog.dart';
import '../../../../core/domain/delivery.dart';
import '../../../../core/i18n/i18n.dart';
// `CartLine` ici est l'entité du feature (voir `cart.dart`) — on masque le
// modèle historique pour éviter toute ambiguïté pendant la migration.
import '../../../../core/models/models.dart' hide CartLine;
import '../../../catalog/domain/entities/catalog_entities.dart';
import '../../../catalog/presentation/bloc/catalog_bloc.dart';
import '../../../catalog/presentation/catalog_ui.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../widgets/press_scale.dart';
import '../../../../widgets/stagger.dart';
import '../cart.dart';
import '../../../checkout/presentation/screens/checkout_flow.dart';
import '../../../checkout/presentation/bloc/delivery_cubit.dart'
    show DeliveryCubit;
import '../../../checkout/presentation/screens/confirm_tunnel.dart';

/// Un plat du catalogue peut être devenu indisponible depuis l'ajout : on
/// n'affiche jamais un CTA de paiement pour une ligne non servable.
bool _hasUnavailable(List<CartLine> lines) => lines.any((line) {
  final item = Catalog.itemById(line.itemId);
  return item != null && !item.available;
});

/// Suite du panier (s04) — logique de continuation partagée : gate livraison
/// satisfait → paiement direct, sinon tunnel de confirmation (pin + repère).
Future<void> continueFromCart(BuildContext context) async {
  final cart = context.read<CartCubit>().state;
  if (cart.isEmpty) return;
  if (_hasUnavailable(cart.lines)) return;
  // Le gate doit connaître les ObjectId du catalogue actif avant de décider
  // s'il faut ouvrir le tunnel ou aller directement au paiement.
  final catalog = context.read<CatalogBloc?>();
  if (catalog != null) {
    context.read<DeliveryCubit>().setActiveRestaurants(
      restaurantsToUi(catalog.state.restaurants, zones: catalog.state.zones),
    );
  }
  if (context.read<DeliveryCubit>().deliveryGateSatisfied(cart.lines)) {
    await pushTakeover(context, const CheckoutFlow());
    return;
  }
  await pushTakeover(context, const ConfirmTunnel());
}

/// Éditeur du panier — lignes avec steppers + suppression, résumé honnête,
/// CTA paramétrable. Utilisé par l'étape 1 de l'onglet Commandes.
class CartLinesEditor extends StatelessWidget {
  const CartLinesEditor({
    super.key,
    required this.ctaLabel,
    required this.onContinue,
  });

  final String ctaLabel;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartCubit>().state;
    // `T?` rend la dépendance optionnelle : un test isolé peut monter cet
    // éditeur sans CatalogBloc, le catalogue legacy reste utilisable.
    final apiRestaurants =
        context.watch<CatalogBloc?>()?.state.restaurants ??
        const <Restaurant>[];
    final ids = cart.restaurantIds;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t('client.cart.sessionNote'), style: KimchiTheme.caption),
        const SizedBox(height: 8),
        for (final (gi, id) in ids.indexed) ...[
          if (gi > 0) const SizedBox(height: 20),
          _GroupBlock(
            restaurantId: id,
            apiRestaurants: apiRestaurants,
            staggerBase: gi * 10,
          ),
        ],
        const SizedBox(height: 16),
        // Pied global utile seulement à plusieurs restos (sinon le résumé
        // du groupe suffit — pas de sous-total en double).
        if (ids.length > 1)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: KimchiColors.surface,
              borderRadius: BorderRadius.circular(KimchiRadius.x2l),
              border: Border.all(color: KimchiColors.sandStrong),
              boxShadow: KimchiShadows.card,
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        t('client.cart.subtotal'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          color: KimchiColors.inkSoft,
                        ),
                      ),
                    ),
                    Text(
                      formatXof(cart.subtotalXof),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: KimchiColors.ink,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  t('client.cart.multiFeesMany', {'count': ids.length}),
                  style: KimchiTheme.caption,
                ),
              ],
            ),
          ),
        if (ids.length > 1) const SizedBox(height: 16),
        if (_hasUnavailable(cart.lines)) ...[
          const SizedBox(height: 12),
          Text(
            t('client.cart.unavailable'),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: KimchiColors.primary,
            ),
          ),
        ],
        const SizedBox(height: 16),
        CartContinueCta(
          enabled:
              cart.isNotEmpty &&
              !_hasUnavailable(cart.lines) &&
              ids.every((id) {
                final r = restaurantUiById(id, apiRestaurants);
                // Minimum inconnu : le serveur reste la source de vérité, on
                // ne bloque pas l'utilisateur sur une valeur non fournie.
                return r == null ||
                    cart.subtotalXofByRestaurant(id) >= r.minOrderXof;
              }),
          label: ctaLabel,
          onTap: onContinue,
        ),
        const SizedBox(height: 8),
        PressScale(
          onTap: () {
            final id = ids.firstOrNull;
            if (id != null) {
              pushInShell(context, restaurantPage(id));
            } else {
              openTab(context, ShellCubit.tabSearch);
            }
          },
          child: Text(
            t('client.cart.seeMenu'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: KimchiColors.primary,
            ),
          ),
        ),
      ],
    );
  }
}

/// Bloc d'un restaurant : carte profil + lignes + résumé/min du groupe.
class _GroupBlock extends StatelessWidget {
  const _GroupBlock({
    required this.restaurantId,
    required this.apiRestaurants,
    required this.staggerBase,
  });

  final String restaurantId;
  final Iterable<Restaurant> apiRestaurants;
  final int staggerBase;

  @override
  Widget build(BuildContext context) {
    final delivery = context.watch<DeliveryCubit>().state;
    final cart = context.watch<CartCubit>().state;
    final restaurant = restaurantUiById(restaurantId, apiRestaurants);
    if (restaurant == null) {
      return _UnknownRestaurantGroup(restaurantId: restaurantId);
    }
    final lines = cart.linesByRestaurant(restaurantId);
    final logo = restaurant.photos.firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Carte profil du resto — avatar + nom + zone, tap = menu.
        PressScale(
          onTap: () => pushInShell(context, restaurantPage(restaurant.id)),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: KimchiColors.surface,
              borderRadius: BorderRadius.circular(KimchiRadius.x2l),
              border: Border.all(color: KimchiColors.sandStrong),
              boxShadow: KimchiShadows.card,
            ),
            child: Row(
              children: [
                ClipOval(
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: logo != null
                        ? Image.asset(logo, fit: BoxFit.cover)
                        : Center(
                            child: Text(
                              restaurant.name.substring(0, 1).toUpperCase(),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: KimchiColors.primary,
                              ),
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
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
                          fontWeight: FontWeight.w600,
                          color: KimchiColors.ink,
                        ),
                      ),
                      Text(
                        t('client.zones.${currentZoneId()}'),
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
        const SizedBox(height: 12),
        for (final (i, line) in lines.indexed)
          Stagger(
            index: staggerBase + i,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: CartLineCard(line: line),
            ),
          ),
        CartSummary(
          restaurant: restaurant,
          subtotalXof: cart.subtotalXofByRestaurant(restaurantId),
          gateSatisfied:
              delivery.pin != null &&
              delivery.decisions.containsKey(restaurantId),
          feeXof: delivery.decisions.containsKey(restaurantId)
              ? delivery.feeFor(restaurantId)
              : null,
          distanceKm: delivery.distances[restaurantId],
        ),
      ],
    );
  }
}

/// Groupe dont le restaurant n'est ni dans le catalogue API chargé ni dans le
/// catalogue de démonstration : on affiche les lignes telles quelles (prix
/// instantanés du panier) sans inventer de nom, d'horaires ni de minimum.
class _UnknownRestaurantGroup extends StatelessWidget {
  const _UnknownRestaurantGroup({required this.restaurantId});

  final String restaurantId;

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartCubit>().state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t('client.detail.notFound'), style: KimchiTheme.body),
        const SizedBox(height: 8),
        for (final line in cart.linesByRestaurant(restaurantId))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              '${line.quantity} × ${line.name} · ${formatXof(line.totalXof)}',
              style: KimchiTheme.caption,
            ),
          ),
      ],
    );
  }
}

class CartLineCard extends StatelessWidget {
  const CartLineCard({super.key, required this.line});

  final CartLine line;

  @override
  Widget build(BuildContext context) {
    final cart = context.read<CartCubit>();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: KimchiColors.surface,
        borderRadius: BorderRadius.circular(KimchiRadius.xl),
        border: Border.all(color: KimchiColors.sandStrong),
        boxShadow: KimchiShadows.card,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KimchiTheme.body.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 3),
                Text(formatXof(line.priceXof), style: KimchiTheme.price),
                if (line.note != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    '« ${line.note} »',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KimchiTheme.cardSubtitle.copyWith(
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ],
            ),
          ),
          QtyStepper(
            qty: line.quantity,
            onDecrease: () => cart.setQuantity(line.itemId, line.quantity - 1),
            onIncrease: () => cart.setQuantity(line.itemId, line.quantity + 1),
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(
              LucideIcons.trash2,
              size: 20,
              color: KimchiColors.inkSoft,
            ),
            onPressed: () => cart.remove(line.itemId),
          ),
        ],
      ),
    );
  }
}

class QtyStepper extends StatelessWidget {
  const QtyStepper({
    super.key,
    required this.qty,
    required this.onDecrease,
    required this.onIncrease,
  });

  final int qty;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      decoration: BoxDecoration(
        color: KimchiColors.sand.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StepRound(icon: LucideIcons.minus, onTap: onDecrease),
          SizedBox(
            width: 26,
            child: Text(
              '$qty',
              textAlign: TextAlign.center,
              style: KimchiTheme.badge.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: KimchiColors.ink,
              ),
            ),
          ),
          _StepRound(icon: LucideIcons.plus, onTap: onIncrease),
        ],
      ),
    );
  }
}

class _StepRound extends StatelessWidget {
  const _StepRound({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: KimchiColors.surface,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: KimchiColors.deep.withValues(alpha: 0.08),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Icon(icon, size: 15, color: KimchiColors.ink),
      ),
    );
  }
}

class CartSummary extends StatelessWidget {
  const CartSummary({
    super.key,
    required this.restaurant,
    required this.subtotalXof,
    required this.gateSatisfied,
    required this.feeXof,
    required this.distanceKm,
  });

  final RestaurantModel restaurant;
  final int subtotalXof;
  final bool gateSatisfied;
  final int? feeXof;
  final double? distanceKm;

  @override
  Widget build(BuildContext context) {
    final belowMinimum = subtotalXof < restaurant.minOrderXof;
    // Promotion locale : aucun `!` dans le résumé, même si un futur
    // refactoring déplace les gardes ci-dessous.
    final fee = feeXof;
    final distance = distanceKm;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: KimchiColors.surface,
        borderRadius: BorderRadius.circular(KimchiRadius.x2l),
        border: Border.all(color: KimchiColors.sandStrong),
        boxShadow: KimchiShadows.card,
      ),
      child: Column(
        children: [
          _SummaryRow(
            label: t('client.cart.subtotal'),
            value: formatXof(subtotalXof),
          ),
          const SizedBox(height: 6),
          if (gateSatisfied && fee != null) ...[
            if (distance != null)
              _SummaryRow(
                label: t('client.cart.distanceEstimate', {
                  'km': formatDistanceKm(distance, locale: I18n.localeName),
                }),
                value: '',
              ),
            _SummaryRow(label: t('client.cart.fee'), value: formatXof(fee)),
            const Divider(height: 20, color: KimchiColors.sandStrong),
            _SummaryRow(
              label: t('client.cart.total'),
              value: formatXof(subtotalXof + fee),
              bold: true,
              valueColor: KimchiColors.primary,
            ),
          ] else ...[
            _SummaryRow(label: t('client.cart.feeNextStep'), value: ''),
          ],
          if (belowMinimum) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: KimchiColors.accent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(KimchiRadius.lg),
              ),
              child: Text(
                t('client.cart.belowMinimum', {
                  'min': formatXof(restaurant.minOrderXof),
                }),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: KimchiColors.ink,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.valueColor = KimchiColors.ink,
  });

  final String label;
  final String value;
  final bool bold;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
              color: bold ? KimchiColors.ink : KimchiColors.inkSoft,
            ),
          ),
        ),
        if (value.isNotEmpty)
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: valueColor,
            ),
          ),
      ],
    );
  }
}

class CartContinueCta extends StatelessWidget {
  const CartContinueCta({
    super.key,
    required this.enabled,
    required this.label,
    required this.onTap,
  });

  final bool enabled;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: enabled ? onTap : () {},
      child: Opacity(
        opacity: enabled ? 1 : 0.4,
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: KimchiColors.primary,
            borderRadius: BorderRadius.circular(999),
            boxShadow: KimchiShadows.card,
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: KimchiColors.ivory,
            ),
          ),
        ),
      ),
    );
  }
}
