import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/kimchi_icons.dart';

import '../../../../app/navigation.dart';
import '../../../../core/domain/delivery.dart';
import '../../../../core/i18n/i18n.dart';
import '../../../../core/location/location_picker.dart';
import '../../../../core/location/location_service.dart';
import '../../../../core/models/models.dart' hide CartLine;
import '../../../cart/presentation/cart.dart';
import '../../../catalog/domain/entities/catalog_entities.dart';
import '../../../catalog/presentation/bloc/catalog_bloc.dart';
import '../../../catalog/presentation/catalog_ui.dart';
import '../bloc/delivery_cubit.dart' show DeliveryCubit, FulfillmentMode;
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../widgets/press_scale.dart';
import '../../../../widgets/restaurant_card.dart';
import '../screens/address_map_screen.dart';
import 'checkout_widgets.dart';

/// Etape Infos du tunnel de confirmation (multi-restos) — par groupe :
/// recap, statut, Livraison/Retrait, fee ou bannière ; adresse + repère
/// partagés (un pin) affichés si au moins un groupe est livré ; puis contact,
/// instructions, promo, prix global. Le CTA sticky vit dans [ConfirmTunnel].
class InfoStep extends StatelessWidget {
  const InfoStep({
    super.key,
    required this.pin,
    required this.decisions,
    required this.landmarkController,
    required this.contactController,
    required this.instructionsController,
    required this.promoController,
    required this.instructionsExpanded,
    required this.promoExpanded,
    required this.onPin,
    required this.onLandmarkChanged,
    required this.onContactChanged,
    required this.onInstructionsChanged,
    required this.onPromoChanged,
    required this.onFulfillmentSelected,
    required this.onToggleInstructions,
    required this.onTogglePromo,
    required this.onRetryDecision,
    this.locationService,
  });

  final ZonePoint? pin;
  final Map<String, DeliveryDecision> decisions;
  final TextEditingController landmarkController;
  final TextEditingController contactController;
  final TextEditingController instructionsController;
  final TextEditingController promoController;
  final bool instructionsExpanded;
  final bool promoExpanded;
  final ValueChanged<ZonePoint> onPin;
  final ValueChanged<String> onLandmarkChanged;
  final ValueChanged<String> onContactChanged;
  final ValueChanged<String> onInstructionsChanged;
  final ValueChanged<String> onPromoChanged;
  final void Function(String restaurantId, FulfillmentMode mode)
  onFulfillmentSelected;
  final VoidCallback onToggleInstructions;
  final VoidCallback onTogglePromo;
  final VoidCallback onRetryDecision;
  final LocationService? locationService;

  Future<void> _openMap(BuildContext context) async {
    final result = await pushTakeover<(ZonePoint, String)>(
      context,
      AddressMapScreen(
        initialPin: pin,
        landmark: landmarkController.text,
        locationService: locationService,
      ),
    );
    if (result != null && context.mounted) {
      onPin(result.$1);
      landmarkController.text = result.$2;
      onLandmarkChanged(result.$2);
    }
  }

  /// « Me localiser » sans quitter l'étape Infos : même service, mêmes
  /// erreurs, repère pré-rempli avec les coordonnées réelles.
  Future<void> _locateMe(BuildContext context) async {
    final position = await pickCurrentLocation(
      context,
      service: locationService,
    );
    if (position == null || !context.mounted) return;
    onPin(ZonePoint(lat: position.lat, lng: position.lng));
    if (landmarkController.text.trim().isEmpty) {
      final label = t('client.location.coordinates', {
        'lat': position.lat.toStringAsFixed(5),
        'lng': position.lng.toStringAsFixed(5),
      });
      landmarkController.text = label;
      onLandmarkChanged(label);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartCubit>().state;
    final delivery = context.watch<DeliveryCubit>().state;
    // Provider optionnel : le tunnel peut être monté isolément sans catalogue
    // API ; le fallback legacy de `restaurantUiById` reste honnête.
    final apiRestaurants =
        context.watch<CatalogBloc?>()?.state.restaurants ??
        const <Restaurant>[];
    final ids = cart.restaurantIds;
    final anyDelivery = delivery.restaurantIdsNeedingAddress(ids).isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (gi, id) in ids.indexed) ...[
          if (gi > 0) const SizedBox(height: 20),
          _GroupBlock(
            restaurantId: id,
            apiRestaurants: apiRestaurants,
            decision: decisions[id],
            onFulfillmentSelected: onFulfillmentSelected,
            onRetryDecision: onRetryDecision,
          ),
        ],
        if (anyDelivery) ...[
          const SizedBox(height: 20),
          ConfirmSectionTitle(t('client.confirm.addressTitle')),
          const SizedBox(height: 8),
          // L'adresse texte suffit : le pin n'est qu'un repère facultatif.
          KimchiConfirmField(
            controller: landmarkController,
            hint: t('client.confirm.addressHint'),
            prefix: const Icon(
              LucideIcons.mapPin,
              size: 18,
              color: KimchiColors.inkSoft,
            ),
            onChanged: onLandmarkChanged,
          ),
          const SizedBox(height: 12),
          Text(t('client.confirm.mapOptional'), style: KimchiTheme.caption),
          const SizedBox(height: 8),
          DeliveryAddressCard(
            pin: pin,
            landmark: landmarkController.text,
            onTap: () => _openMap(context),
          ),
          const SizedBox(height: 8),
          // L'aperçu est volontairement non interactif (lecture seule) : ces
          // deux actions explicites disent comment passer à la vraie carte ou
          // se localiser immédiatement.
          Row(
            children: [
              Expanded(
                child: _MapAction(
                  icon: LucideIcons.map,
                  label: t('client.location.openInteractiveMap'),
                  onTap: () => _openMap(context),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MapAction(
                  icon: LucideIcons.locateFixed,
                  label: t('client.location.locateMe'),
                  onTap: () => _locateMe(context),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 20),
        ConfirmSectionTitle(t('client.confirm.contactTitle')),
        const SizedBox(height: 8),
        KimchiConfirmField(
          controller: contactController,
          hint: t('client.confirm.contactHint'),
          keyboardType: TextInputType.phone,
          prefix: const Icon(
            LucideIcons.phone,
            size: 18,
            color: KimchiColors.inkSoft,
          ),
          onChanged: onContactChanged,
        ),
        const SizedBox(height: 20),
        ExpandableField(
          title: t('client.confirm.instructionsTitle'),
          expanded: instructionsExpanded,
          onToggle: onToggleInstructions,
          controller: instructionsController,
          hint: t('client.confirm.instructionsHint'),
          onChanged: onInstructionsChanged,
        ),
        const SizedBox(height: 16),
        ExpandableField(
          title: t('client.confirm.promoTitle'),
          expanded: promoExpanded,
          onToggle: onTogglePromo,
          controller: promoController,
          hint: t('client.confirm.promoHint'),
          onChanged: onPromoChanged,
        ),
        const SizedBox(height: 20),
        ConfirmPriceSummary(
          subtotalXof: cart.subtotalXof,
          feesByRestaurant: {for (final id in ids) id: delivery.feeFor(id)},
        ),
      ],
    );
  }
}

/// Action compacte sous l'aperçu carte : icône Lucide + libellé explicite,
/// mêmes surfaces que les autres cartes du tunnel.
class _MapAction extends StatelessWidget {
  const _MapAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: KimchiColors.surface,
          borderRadius: BorderRadius.circular(KimchiRadius.lg),
          border: Border.all(color: KimchiColors.sandStrong),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: KimchiColors.primary),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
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

/// Bloc d'un restaurant : recap, statut, Livraison/Retrait, fee ou bannière.
class _GroupBlock extends StatelessWidget {
  const _GroupBlock({
    required this.restaurantId,
    required this.apiRestaurants,
    required this.decision,
    required this.onFulfillmentSelected,
    required this.onRetryDecision,
  });

  final String restaurantId;
  final Iterable<Restaurant> apiRestaurants;
  final DeliveryDecision? decision;
  final void Function(String restaurantId, FulfillmentMode mode)
  onFulfillmentSelected;
  final VoidCallback onRetryDecision;

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartCubit>().state;
    final delivery = context.watch<DeliveryCubit>().state;
    final restaurant = restaurantUiById(restaurantId, apiRestaurants);
    if (restaurant == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(t('client.detail.notFound'), style: KimchiTheme.body),
      );
    }
    final fulfillment = delivery.fulfillmentOf(restaurantId);
    final isDelivery = fulfillment == FulfillmentMode.delivery;
    final fee = delivery.fees[restaurantId];
    final decision = this.decision;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _OrderRecapCard(
          restaurant: restaurant,
          lines: cart.linesByRestaurant(restaurantId),
        ),
        const SizedBox(height: 12),
        _StatusBanner(restaurant: restaurant),
        const SizedBox(height: 12),
        ConfirmSectionTitle(t('client.confirm.fulfillmentTitle')),
        const SizedBox(height: 8),
        Row(
          children: [
            FulfillmentChoiceCard(
              icon: LucideIcons.bike,
              title: t('client.confirm.deliveryTitle'),
              subtitle: t('client.confirm.deliverySubtitle'),
              selected: isDelivery,
              onTap: () =>
                  onFulfillmentSelected(restaurantId, FulfillmentMode.delivery),
            ),
            const SizedBox(width: 12),
            FulfillmentChoiceCard(
              icon: LucideIcons.store,
              title: t('client.confirm.pickupTitle'),
              subtitle: t('client.confirm.pickupSubtitle'),
              selected: !isDelivery,
              onTap: () =>
                  onFulfillmentSelected(restaurantId, FulfillmentMode.pickup),
            ),
          ],
        ),
        if (isDelivery) ...[
          const SizedBox(height: 12),
          if (fee != null)
            ConfirmPriceRow(label: t('client.cart.fee'), value: formatXof(fee)),
          if (decision != null && decision is! DeliveryDeliverable) ...[
            const SizedBox(height: 12),
            DeliveryAlertBanner(result: decision, onRetry: onRetryDecision),
          ],
        ],
      ],
    );
  }
}

/// Carte recap commande — photo + nom resto + compteur, puis lignes reelles.
class _OrderRecapCard extends StatelessWidget {
  const _OrderRecapCard({required this.restaurant, required this.lines});

  final RestaurantModel restaurant;
  final List<CartLine> lines;

  @override
  Widget build(BuildContext context) {
    final count = lines.fold(0, (sum, l) => sum + l.quantity);
    final photo = restaurant.photos.firstOrNull;
    return Container(
      padding: const EdgeInsets.all(14),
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
              ClipRRect(
                borderRadius: BorderRadius.circular(KimchiRadius.lg),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: photo != null
                      ? Image.asset(photo, fit: BoxFit.cover)
                      : const ColoredBox(
                          color: KimchiColors.sand,
                          child: Icon(
                            LucideIcons.store,
                            color: KimchiColors.inkSoft,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  restaurant.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: KimchiColors.ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: KimchiColors.sand,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  count == 1
                      ? t('client.confirm.itemsOne')
                      : t('client.confirm.itemsMany', {'count': count}),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: KimchiColors.ink,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 20, color: KimchiColors.sandStrong),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 24,
                    child: Text(
                      '${line.quantity}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: KimchiColors.inkSoft,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      line.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: KimchiColors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatXof(line.totalXof),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: KimchiColors.ink,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Banniere statut — puce Ouvert reelle + prepa reelle, jamais d'ETA inventee.
class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.restaurant});

  final RestaurantModel restaurant;

  @override
  Widget build(BuildContext context) {
    final openNow = restaurant.openNow(DateTime.now());
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: KimchiColors.surface,
        borderRadius: BorderRadius.circular(KimchiRadius.x2l),
        border: Border.all(color: KimchiColors.sandStrong),
      ),
      child: Row(
        children: [
          OpenChip(openNow: openNow),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              t('client.confirm.statusReady', {'min': restaurant.prepTimeMin}),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: KimchiColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
