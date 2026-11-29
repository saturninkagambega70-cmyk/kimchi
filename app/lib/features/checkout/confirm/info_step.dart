import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/theme/kimchi_icons.dart';

import '../../../app/navigation.dart';
import '../../../core/data/catalog.dart';
import '../../../core/domain/delivery.dart';
import '../../../core/i18n/i18n.dart';
import '../../../core/models/models.dart' hide CartLine;
import '../../cart/cart.dart';
import '../presentation/bloc/delivery_cubit.dart'
    show DeliveryCubit, FulfillmentMode;
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/money.dart';
import '../../../widgets/restaurant_card.dart';
import 'address_map_screen.dart';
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

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartCubit>().state;
    final delivery = context.watch<DeliveryCubit>().state;
    final ids = cart.restaurantIds;
    final anyDelivery = delivery.restaurantIdsNeedingPin(ids).isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (gi, id) in ids.indexed) ...[
          if (gi > 0) const SizedBox(height: 20),
          _GroupBlock(
            restaurantId: id,
            decision: decisions[id],
            onFulfillmentSelected: onFulfillmentSelected,
            onRetryDecision: onRetryDecision,
          ),
        ],
        if (anyDelivery) ...[
          const SizedBox(height: 20),
          ConfirmSectionTitle(t('client.confirm.addressTitle')),
          const SizedBox(height: 8),
          DeliveryAddressCard(
            pin: pin,
            landmark: landmarkController.text,
            onTap: () async {
              final result = await pushTakeover<(ZonePoint, String)>(
                context,
                AddressMapScreen(
                  initialPin: pin,
                  landmark: landmarkController.text,
                ),
              );
              if (result != null && context.mounted) {
                onPin(result.$1);
                landmarkController.text = result.$2;
                onLandmarkChanged(result.$2);
              }
            },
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

/// Bloc d'un restaurant : recap, statut, Livraison/Retrait, fee ou bannière.
class _GroupBlock extends StatelessWidget {
  const _GroupBlock({
    required this.restaurantId,
    required this.decision,
    required this.onFulfillmentSelected,
    required this.onRetryDecision,
  });

  final String restaurantId;
  final DeliveryDecision? decision;
  final void Function(String restaurantId, FulfillmentMode mode)
  onFulfillmentSelected;
  final VoidCallback onRetryDecision;

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartCubit>().state;
    final delivery = context.watch<DeliveryCubit>().state;
    final restaurant = Catalog.restaurantById(restaurantId)!;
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
