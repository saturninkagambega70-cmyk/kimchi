import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/theme/kimchi_icons.dart';

import '../../../app/navigation.dart';
import '../../checkout/checkout_flow.dart';
import '../../../core/domain/delivery.dart';
import '../../../core/domain/phone.dart';
import '../../../core/i18n/i18n.dart';
import '../../cart/cart.dart';
import '../presentation/bloc/delivery_cubit.dart';
import '../../../core/theme/app_theme.dart';
import '../../../widgets/press_scale.dart';
import 'checkout_widgets.dart';
import 'info_step.dart';

/// Tunnel de confirmation — route plein ecran (pas de Dialog : pas de bug
/// clavier), AppBar "Confirmation" + retour, indicateur 2 segments
/// Infos → Paiement, corps scrollable, CTA + barre panier sticky en bas.
/// L'etape Paiement reste le [CheckoutFlow] existant, pousse en aval.
class ConfirmTunnel extends StatefulWidget {
  const ConfirmTunnel({super.key});

  @override
  State<ConfirmTunnel> createState() => _ConfirmTunnelState();
}

class _ConfirmTunnelState extends State<ConfirmTunnel> {
  ZonePoint? _pin;
  Map<String, DeliveryDecision> _decisions = {};
  bool _bootstrapped = false;

  final _landmarkController = TextEditingController();
  final _contactController = TextEditingController();
  final _instructionsController = TextEditingController();
  final _promoController = TextEditingController();
  bool _instructionsExpanded = false;
  bool _promoExpanded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_bootstrapped) return;
    _bootstrapped = true;
    final delivery = context.read<DeliveryCubit>().state;
    // Reprend le pin deja confirme et les champs deja saisis, le cas echeant.
    _pin = delivery.pin;
    _decisions = Map.of(delivery.decisions);
    _landmarkController.text = delivery.landmark ?? '';
    _contactController.text = delivery.contactPhone ?? '';
    _instructionsController.text = delivery.specialInstructions ?? '';
    _promoController.text = delivery.promoCode ?? '';
  }

  @override
  void dispose() {
    _landmarkController.dispose();
    _contactController.dispose();
    _instructionsController.dispose();
    _promoController.dispose();
    super.dispose();
  }

  bool get _contactValid =>
      normalizePhone(_contactController.text.trim()) != null;

  Future<void> _continue() async {
    final cart = context.read<CartCubit>().state;
    final delivery = context.read<DeliveryCubit>();
    if (!_contactValid) {
      return;
    }
    delivery.setContactPhone(_contactController.text);
    // Re-vérifie le pin pour CHAQUE groupe (fees via le gate multi-restos).
    final pin = _pin;
    final needsPin = cart.restaurantIds.any(
      (id) => delivery.state.fulfillmentOf(id) == FulfillmentMode.delivery,
    );
    if (needsPin) {
      if (pin == null) return;
      final decisions = delivery.confirmDeliveryLocation(
        lat: pin.lat,
        lng: pin.lng,
        landmark: _landmarkController.text,
        restaurantIds: cart.restaurantIds,
      );
      if (!mounted) return;
      setState(() => _decisions = Map.of(decisions));
    }
    // Chaque groupe doit être valide (min atteint, livrable ou retrait
    // autorisé) — sinon les bannières affichent le blocage.
    if (!mounted) return;
    final groupsValid = cart.restaurantIds.every(
      (id) => delivery.groupValid(
        id,
        subtotalXof: cart.subtotalXofByRestaurant(id),
      ),
    );
    if (!groupsValid) {
      return;
    }
    await pushTakeover(context, const CheckoutFlow());
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartCubit>().state;
    final needsPin = context
        .watch<DeliveryCubit>()
        .state
        .restaurantIdsNeedingPin(cart.restaurantIds);
    final cta = infoCtaState(
      needsPin: needsPin.isNotEmpty,
      hasPin: _pin != null,
      contactValid: _contactValid,
    );

    return Scaffold(
      backgroundColor: KimchiColors.ivory,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: PressScale(
            onTap: () => Navigator.of(context).maybePop(),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: KimchiColors.surface,
                shape: BoxShape.circle,
                boxShadow: KimchiShadows.card,
              ),
              child: const Icon(
                LucideIcons.chevronLeft,
                color: KimchiColors.ink,
              ),
            ),
          ),
        ),
        title: Text(t('client.confirm.title'), style: KimchiTheme.h2),
        centerTitle: false,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: _TunnelProgress(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              child: InfoStep(
                pin: _pin,
                decisions: _decisions,
                landmarkController: _landmarkController,
                contactController: _contactController,
                instructionsController: _instructionsController,
                promoController: _promoController,
                instructionsExpanded: _instructionsExpanded,
                promoExpanded: _promoExpanded,
                onPin: (p) => setState(() {
                  _pin = p;
                  _decisions = {};
                }),
                onLandmarkChanged: (_) => setState(() {}),
                onContactChanged: (v) {
                  context.read<DeliveryCubit>().setContactPhone(v);
                  setState(() {});
                },
                onInstructionsChanged: (v) =>
                    context.read<DeliveryCubit>().setSpecialInstructions(v),
                onPromoChanged: (v) =>
                    context.read<DeliveryCubit>().setPromoCode(v),
                onFulfillmentSelected: (id, m) {
                  context.read<DeliveryCubit>().setFulfillment(id, m);
                  setState(() => _decisions = {});
                },
                onToggleInstructions: () => setState(
                  () => _instructionsExpanded = !_instructionsExpanded,
                ),
                onTogglePromo: () =>
                    setState(() => _promoExpanded = !_promoExpanded),
                onRetryDecision: _continue,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            decoration: const BoxDecoration(
              color: KimchiColors.surface,
              border: Border(top: BorderSide(color: KimchiColors.sandStrong)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ConfirmCta(
                  label: cta.label,
                  enabled: cta.enabled,
                  onTap: _continue,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Indicateur 2 etapes sobre — deux segments de ligne fine, celui en cours
/// en primary, celui a venir en sandStrong. Etape Infos active.
class _TunnelProgress extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final labels = [
      t('client.confirm.stepInfo'),
      t('client.confirm.stepPayment'),
    ];
    return Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < 2; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
                  child: Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: i == 0
                          ? KimchiColors.primary
                          : KimchiColors.sandStrong,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final label in labels)
              Text(
                label,
                style: KimchiTheme.caption.copyWith(
                  fontWeight: FontWeight.w600,
                  color: KimchiColors.inkSoft,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
