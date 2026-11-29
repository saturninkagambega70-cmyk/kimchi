import 'package:flutter/material.dart';
import '../../../../core/theme/kimchi_icons.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/domain/delivery.dart';
import '../../../../core/i18n/i18n.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../widgets/press_scale.dart';
import 'tile_config.dart';

/// Widgets partages du tunnel de confirmation — assemblés au fur et a mesure
/// des besoins d'info_step / confirm_tunnel, sans pre-extraction speculative.
/// Tous reprennent les styles Kimchi existants (pilule primary, champs
/// sandStrong/primary, carte surface x2l).

/// Titre de section — label 13 w600 ink, convention des formulaires Kimchi.
class ConfirmSectionTitle extends StatelessWidget {
  const ConfirmSectionTitle(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: KimchiColors.ink,
      ),
    );
  }
}

/// Champ de saisie Kimchi — fond surface, bordure sandStrong, focus primary.
/// Meme style que le champ repere du gate et le champ telephone du checkout.
class KimchiConfirmField extends StatelessWidget {
  const KimchiConfirmField({
    super.key,
    required this.controller,
    required this.hint,
    this.keyboardType,
    this.prefix,
    this.maxLines = 1,
    this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final TextInputType? keyboardType;
  final Widget? prefix;
  final int maxLines;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      onChanged: onChanged,
      style: const TextStyle(fontSize: 14, color: KimchiColors.ink),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 13, color: KimchiColors.inkSoft),
        prefixIcon: prefix,
        filled: true,
        fillColor: KimchiColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KimchiRadius.x2l),
          borderSide: const BorderSide(color: KimchiColors.sandStrong),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KimchiRadius.x2l),
          borderSide: const BorderSide(color: KimchiColors.primary),
        ),
      ),
    );
  }
}

/// Carte de choix Livraison / Retrait — icone + titre + sous-titre,
/// selection = bordure primary, neutre sinon.
class FulfillmentChoiceCard extends StatelessWidget {
  const FulfillmentChoiceCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: PressScale(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: KimchiColors.surface,
            borderRadius: BorderRadius.circular(KimchiRadius.x2l),
            border: Border.all(
              color: selected ? KimchiColors.primary : KimchiColors.sandStrong,
              width: selected ? 1.6 : 1,
            ),
            boxShadow: KimchiShadows.card,
          ),
          child: Column(
            children: [
              Icon(icon, size: 22, color: KimchiColors.primary),
              const SizedBox(height: 6),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: KimchiColors.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  color: KimchiColors.inkSoft,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ligne du resume de prix — memes proportions que _SummaryRow du panier.
class ConfirmPriceRow extends StatelessWidget {
  const ConfirmPriceRow({
    super.key,
    required this.label,
    required this.value,
    this.bold = false,
  });

  final String label;
  final String value;
  final bool bold;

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
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            color: bold ? KimchiColors.primary : KimchiColors.ink,
          ),
        ),
      ],
    );
  }
}

/// Resume de prix multi-restos — sous-total + fees par groupe (0 en retrait)
/// + total global.
class ConfirmPriceSummary extends StatelessWidget {
  const ConfirmPriceSummary({
    super.key,
    required this.subtotalXof,
    required this.feesByRestaurant,
  });

  final int subtotalXof;
  final Map<String, int> feesByRestaurant;

  @override
  Widget build(BuildContext context) {
    final fees = feesByRestaurant.values.fold(0, (s, f) => s + f);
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
          ConfirmPriceRow(
            label: t('client.cart.subtotal'),
            value: formatXof(subtotalXof),
          ),
          if (fees > 0) ...[
            const SizedBox(height: 6),
            ConfirmPriceRow(
              label: t('client.cart.fee'),
              value: formatXof(fees),
            ),
          ],
          const Divider(height: 20, color: KimchiColors.sandStrong),
          ConfirmPriceRow(
            label: t('client.cart.total'),
            value: formatXof(subtotalXof + fees),
            bold: true,
          ),
        ],
      ),
    );
  }
}

/// CTA pilule contextuel — libelle explicite tant qu'il manque un element,
/// actif vers le paiement une fois complet. Meme style que _ContinueCta.
class ConfirmCta extends StatelessWidget {
  const ConfirmCta({
    super.key,
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool enabled;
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
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: KimchiColors.primary,
            borderRadius: BorderRadius.circular(999),
            boxShadow: KimchiShadows.card,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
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

/// Banniere d'alerte de position — reprend le pattern du gate livraison :
/// hors zone / trop loin / retrait seul, avec action de re-verification.
class DeliveryAlertBanner extends StatelessWidget {
  const DeliveryAlertBanner({super.key, required this.result, this.onRetry});

  final DeliveryDecision result;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final (warn, message) = switch (result) {
      DeliveryBlocked(:final reason) => (
        true,
        reason == 'out-of-zone'
            ? t('client.location.outOfZone')
            : t('client.location.tooFar'),
      ),
      DeliveryPickupOnly() => (false, t('client.location.pickupOnly')),
      DeliveryDeliverable() => (false, ''),
    };
    if (message.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: warn
            ? KimchiColors.primary.withValues(alpha: 0.10)
            : KimchiColors.accent.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(KimchiRadius.x2l),
        border: Border.all(
          color: warn
              ? KimchiColors.primary.withValues(alpha: 0.30)
              : KimchiColors.accent.withValues(alpha: 0.40),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                warn ? LucideIcons.alertCircle : LucideIcons.store,
                size: 16,
                color: warn ? KimchiColors.primary : KimchiColors.ink,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: warn ? KimchiColors.primary : KimchiColors.ink,
                  ),
                ),
              ),
            ],
          ),
          if (onRetry != null && warn) ...[
            const SizedBox(height: 10),
            PressScale(
              onTap: onRetry!,
              child: Text(
                t('client.confirm.retryCheck'),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: KimchiColors.primary,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Bloc repliable — titre + action "Ajouter ⌄", champ revele au tap.
/// Meme traitement pour instructions speciales et code promo.
class ExpandableField extends StatelessWidget {
  const ExpandableField({
    super.key,
    required this.title,
    required this.expanded,
    required this.onToggle,
    required this.controller,
    required this.hint,
    this.keyboardType,
    this.onChanged,
  });

  final String title;
  final bool expanded;
  final VoidCallback onToggle;
  final TextEditingController controller;
  final String hint;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: ConfirmSectionTitle(title)),
            PressScale(
              onTap: onToggle,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    t('client.confirm.add'),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: KimchiColors.primary,
                    ),
                  ),
                  Icon(
                    expanded ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                    size: 18,
                    color: KimchiColors.primary,
                  ),
                ],
              ),
            ),
          ],
        ),
        if (expanded) ...[
          const SizedBox(height: 8),
          KimchiConfirmField(
            controller: controller,
            hint: hint,
            keyboardType: keyboardType,
            onChanged: onChanged,
          ),
        ],
      ],
    );
  }
}

/// Carte adresse compacte — récap cliquable vers la page carte dédiée
/// (pattern Uber Eats « Deliver To ») : mini-aperçu lecture seule + repère.
/// État vide : pin + « Choisir sur la carte » + chevron.
class DeliveryAddressCard extends StatelessWidget {
  const DeliveryAddressCard({
    super.key,
    required this.pin,
    required this.landmark,
    required this.onTap,
  });

  final ZonePoint? pin;
  final String? landmark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pin = this.pin;
    final mark = landmark?.trim();
    return Container(
      decoration: BoxDecoration(
        color: KimchiColors.surface,
        borderRadius: BorderRadius.circular(KimchiRadius.xl),
        border: Border.all(color: KimchiColors.sandStrong),
        boxShadow: KimchiShadows.card,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(KimchiRadius.xl),
        child: PressScale(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Mini aperçu OSM (120px, coins hauts arrondis) ou
              // placeholder carte en état vide — toute la carte est le bouton
              // (pas de CTA interne). Lecture seule : aucun geste capté.
              SizedBox(
                height: 120,
                width: double.infinity,
                child: IgnorePointer(
                  child: pin == null
                      ? const ColoredBox(
                          color: KimchiColors.sand,
                          child: Center(
                            child: Icon(
                              LucideIcons.map,
                              color: KimchiColors.inkSoft,
                              size: 36,
                            ),
                          ),
                        )
                      : FlutterMap(
                          options: MapOptions(
                            initialCenter: LatLng(pin.lat, pin.lng),
                            initialZoom: 15,
                            interactionOptions: const InteractionOptions(
                              flags: InteractiveFlag.none,
                            ),
                          ),
                          children: [
                            TileLayer(
                              urlTemplate: TileConfig.tileUrlTemplate,
                              userAgentPackageName:
                                  TileConfig.userAgentPackageName,
                            ),
                            MarkerLayer(
                              markers: [
                                Marker(
                                  point: LatLng(pin.lat, pin.lng),
                                  width: 32,
                                  height: 32,
                                  alignment: Alignment.topCenter,
                                  child: const Icon(
                                    LucideIcons.mapPin,
                                    size: 32,
                                    color: KimchiColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                ),
              ),

              // 2. Adresse + repère + chevron (état vide : invite, sans CTA
              // interne — toute la carte est tapable).
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: const BoxDecoration(
                        color: KimchiColors.sand,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        LucideIcons.locateFixed,
                        color: KimchiColors.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pin == null
                                ? t('client.location.chooseOnMap')
                                : t('client.confirm.addressTitle'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: KimchiColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            mark == null || mark.isEmpty
                                ? t('client.location.landmark')
                                : mark,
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
                    const Icon(
                      LucideIcons.chevronRight,
                      color: KimchiColors.inkSoft,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Etat CTA de l'etape Infos (multi-restos) — priorite : adresse texte (si au
/// moins un groupe livré) -> contact. Le pin carte est optionnel. La validité
/// fine de chaque groupe (min, livrabilité) est contrôlée dans `_continue`.
({String label, bool enabled}) infoCtaState({
  required bool needsAddress,
  required bool hasAddress,
  required bool contactValid,
}) {
  if (needsAddress && !hasAddress) {
    return (label: t('client.confirm.ctaAddress'), enabled: false);
  }
  if (!contactValid) {
    return (label: t('client.confirm.ctaContact'), enabled: false);
  }
  return (label: t('client.confirm.ctaContinue'), enabled: true);
}
