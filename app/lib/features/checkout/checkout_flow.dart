import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/theme/kimchi_icons.dart';

import '../../core/domain/phone.dart';
import '../../core/i18n/i18n.dart';
import '../../core/models/models.dart';
import '../../app/shell_cubit.dart';
import '../auth/presentation/bloc/auth_bloc.dart';
import 'presentation/bloc/delivery_cubit.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/money.dart';
import '../../widgets/press_scale.dart';
import '../../app/navigation.dart';
import '../cart/cart.dart';
import '../orders/domain/entities/order.dart' as api;
import '../orders/presentation/bloc/checkout_bloc.dart';

/// Checkout (s05 + s06) — portage de `checkout-flow.tsx` : identite invite
/// (telephone → OTP), puis paiement prepaye mobile money (BR-03 mode 1).
/// Honnete par construction : la commande n'est creee qu'apres un paiement
/// confirme ; un paiement echoue garde le panier.
class CheckoutFlow extends StatefulWidget {
  const CheckoutFlow({super.key});

  @override
  State<CheckoutFlow> createState() => _CheckoutFlowState();
}

enum _Step { phone, otp, verified }

enum _PayStep { choose, processing, success, failed }

enum _Provider { orange, moov }

class _CheckoutFlowState extends State<CheckoutFlow> {
  _Step _step = _Step.phone;
  _PayStep _payStep = _PayStep.choose;
  _Provider? _provider;
  bool _stepBootstrapped = false;

  final _phoneController = TextEditingController();
  String? _phoneError;
  int _cooldown = 0;
  Timer? _cooldownTimer;
  bool _verifying = false;

  late final List<TextEditingController> _digits;
  late final List<FocusNode> _digitFocus;
  List<String> _createdOrderIds = const [];

  @override
  void initState() {
    super.initState();
    _digits = List.generate(6, (_) => TextEditingController());
    _digitFocus = List.generate(6, (_) => FocusNode());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Compte deja verifie : la porte identite est franchie (BR-09).
    if (!_stepBootstrapped) {
      _stepBootstrapped = true;
      if (context.read<AuthBloc>().state.isAuthenticated) {
        _step = _Step.verified;
      }
    }
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _phoneController.dispose();
    for (final c in _digits) {
      c.dispose();
    }
    for (final f in _digitFocus) {
      f.dispose();
    }
    super.dispose();
  }

  bool get _phoneValid => normalizePhone(_phoneController.text) != null;

  void _onPhoneChanged(String raw) {
    final trimmed = raw.trim();
    setState(() {
      if (trimmed.isEmpty) {
        _phoneError = null;
      } else if (normalizePhone(trimmed) == null) {
        _phoneError = t('client.checkout.invalidPhone');
      } else {
        _phoneError = null;
      }
    });
  }

  void _sendCode() {
    if (!_phoneValid) {
      setState(() => _phoneError = t('client.checkout.invalidPhone'));
      return;
    }
    setState(() {
      _phoneError = null;
      _cooldown = 60;
      _step = _Step.otp;
    });
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_cooldown <= 0) {
        timer.cancel();
        return;
      }
      setState(() => _cooldown--);
    });
  }

  /// Prototype : tout code a 6 chiffres verifie (SMS simule).
  Future<void> _verify() async {
    if (_verifying) return;
    final code = _digits.map((c) => c.text).join();
    if (code.length < 6) return;
    setState(() => _verifying = true);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    // Aucune session fictive : le téléphone sert uniquement de contact.
    context.read<DeliveryCubit>().setContactPhone(_normalizePhone());
    setState(() {
      _verifying = false;
      _step = _Step.verified;
    });
  }

  String _normalizePhone() =>
      normalizePhone(_phoneController.text) ?? _phoneController.text.trim();

  /// Simule la passerelle prépayée : UN règlement → N `POST /orders` (une par
  /// restaurant). Aucune commande n'existe avant confirmation du bloc, et
  /// aucun prix n'est envoyé : le serveur recalcule depuis les menuItems.
  Future<void> _runPayment() async {
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    final delivery = context.read<DeliveryCubit>();
    final user = context.read<AuthBloc>().state.user;
    final cart = context.read<CartCubit>().state;
    final bloc = context.read<CheckoutBloc>();
    // Orange et Moov sont tous deux du mobile money prépayé (BR-03), jamais
    // du cash à la livraison : le mode est porté par le draft, pas par le prix.
    const method = api.PaymentMethod.mobileMoney;
    final drafts = [
      for (final id in cart.restaurantIds)
        api.CreateOrderInput(
          restaurantId: id,
          items: [
            for (final line in cart.linesByRestaurant(id))
              api.CreateOrderItem(
                menuItemId: line.itemId,
                qty: line.quantity,
                note: line.note,
              ),
          ],
          fulfillmentMode:
              delivery.state.fulfillmentOf(id) == FulfillmentMode.pickup
              ? api.FulfillmentMode.pickup
              : api.FulfillmentMode.delivery,
          paymentMethod: method,
          address: delivery.state.landmark,
          contactName: user?.name,
          contactPhone: delivery.state.contactPhone ?? user?.phone,
        ),
    ];
    final done = bloc.stream.firstWhere(
      (s) =>
          s.status == CheckoutStatus.success ||
          s.status == CheckoutStatus.failure,
    );
    bloc.add(CheckoutSubmittedAll(drafts));
    final result = await done;
    if (!mounted) return;
    if (result.isSuccess && result.orders.isNotEmpty) {
      context.read<CartCubit>().clear();
      delivery.clearDeliveryGate();
      setState(() {
        _createdOrderIds = result.orders.map((o) => o.id).toList();
        _payStep = _PayStep.success;
      });
    } else {
      setState(() => _payStep = _PayStep.failed);
    }
  }

  int get _flowStep => _payStep == _PayStep.success ? 3 : 2;

  @override
  Widget build(BuildContext context) {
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
        title: Text(t('client.checkout.pageTitle'), style: KimchiTheme.h2),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: _SegmentProgress(step: _flowStep),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: switch (_payStep) {
                _PayStep.choose => _buildIdentityOrPay(),
                _PayStep.processing => _ProcessingView(
                  providerLabel: t(
                    _provider == _Provider.orange
                        ? 'client.checkout.orange'
                        : 'client.checkout.moov',
                  ),
                ),
                _PayStep.success => _SuccessView(orderIds: _createdOrderIds),
                _PayStep.failed => _FailedView(
                  onRetry: () => setState(() => _payStep = _PayStep.choose),
                ),
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIdentityOrPay() {
    final deliveryCubit = context.watch<DeliveryCubit>();
    final delivery = deliveryCubit.state;
    final cart = context.watch<CartCubit>().state;
    return switch (_step) {
      _Step.phone => _PhoneStep(
        controller: _phoneController,
        error: _phoneError,
        enabled: _phoneValid,
        onChanged: _onPhoneChanged,
        onSubmit: _sendCode,
      ),
      _Step.otp => _OtpStep(
        digits: _digits,
        focusNodes: _digitFocus,
        phone: _normalizePhone(),
        cooldown: _cooldown,
        verifying: _verifying,
        onDigit: (i, v) {
          final clean = v.replaceAll(RegExp(r'\D'), '');
          setState(() {
            if (clean.length > 1) {
              for (var j = 0; j < _digits.length; j++) {
                _digits[j].text = j < clean.length ? clean[j] : '';
              }
            } else {
              _digits[i].text = clean;
            }
          });
          if (clean.length > 1) {
            final next = clean.length.clamp(0, 5);
            if (clean.length >= 6) {
              _digitFocus.last.unfocus();
              _verify();
            } else {
              _digitFocus[next].requestFocus();
            }
            return;
          }
          if (clean.isNotEmpty && i < 5) _digitFocus[i + 1].requestFocus();
          if (_digits.map((c) => c.text).join().length == 6) {
            _digitFocus.last.unfocus();
            _verify();
          }
        },
        onResend: _cooldown <= 0 ? _sendCode : null,
        onEditPhone: () => setState(() => _step = _Step.phone),
        onVerify: _verify,
      ),
      _Step.verified => _VerifiedStep(
        landmark: delivery.landmark,
        summary: deliveryCubit.checkoutSummaryFor(cart.lines),
        provider: _provider,
        onSelectProvider: (p) => setState(() => _provider = p),
        onPay: () {
          if (_provider == null) return;
          setState(() => _payStep = _PayStep.processing);
          _runPayment();
        },
      ),
    };
  }
}

/// Progression 3 segments — Livraison, Paiement, Confirmation.
class _SegmentProgress extends StatelessWidget {
  const _SegmentProgress({required this.step});

  final int step;

  @override
  Widget build(BuildContext context) {
    final labels = [
      t('client.checkout.stepDelivery'),
      t('client.checkout.stepPayment'),
      t('client.checkout.stepConfirm'),
    ];
    return Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < 3; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeOutCubic,
                    height: 6,
                    decoration: BoxDecoration(
                      color: i < step
                          ? KimchiColors.primary
                          : KimchiColors.sand,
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

/// Etape telephone — invite : porte identite non bloquante pour commander,
/// obligatoire pour le paiement prepaye (BR-09 : OTP a chaque checkout).
class _PhoneStep extends StatelessWidget {
  const _PhoneStep({
    required this.controller,
    required this.error,
    required this.enabled,
    required this.onChanged,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final String? error;
  final bool enabled;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t('client.checkout.title'), style: KimchiTheme.h2),
          const SizedBox(height: 8),
          Text(
            t('client.checkout.helper'),
            style: KimchiTheme.body.copyWith(color: KimchiColors.inkSoft),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: controller,
            keyboardType: TextInputType.phone,
            onChanged: onChanged,
            style: const TextStyle(fontSize: 16, color: KimchiColors.ink),
            decoration: InputDecoration(
              prefixText: '+226  ',
              prefixStyle: const TextStyle(color: KimchiColors.inkSoft),
              hintText: t('client.checkout.phonePlaceholder'),
              hintStyle: const TextStyle(color: KimchiColors.inkSoft),
              filled: true,
              fillColor: KimchiColors.surface,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 18,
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
          ),
          if (error != null) ...[
            const SizedBox(height: 8),
            Text(
              error!,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: KimchiColors.primary,
              ),
            ),
          ],
          const SizedBox(height: 24),
          _PrimaryCta(
            label: t('client.checkout.send'),
            enabled: enabled,
            onTap: onSubmit,
          ),
        ],
      ),
    );
  }
}

/// Etape OTP — 6 cases, renvoi avec compte a rebours, retour au numero.
class _OtpStep extends StatelessWidget {
  const _OtpStep({
    required this.digits,
    required this.focusNodes,
    required this.phone,
    required this.cooldown,
    required this.verifying,
    required this.onDigit,
    required this.onResend,
    required this.onEditPhone,
    required this.onVerify,
  });

  final List<TextEditingController> digits;
  final List<FocusNode> focusNodes;
  final String phone;
  final int cooldown;
  final bool verifying;
  final void Function(int, String) onDigit;
  final VoidCallback? onResend;
  final VoidCallback onEditPhone;
  final VoidCallback onVerify;

  @override
  Widget build(BuildContext context) {
    final codeLen = digits.map((c) => c.text).join().length;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t('client.onboarding.otp.title'), style: KimchiTheme.h2),
          const SizedBox(height: 8),
          Text(
            t('client.onboarding.otp.body', {'phone': phone}),
            style: KimchiTheme.body.copyWith(color: KimchiColors.inkSoft),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              for (var i = 0; i < digits.length; i++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(left: i == 0 ? 0 : 8),
                    child: TextField(
                      controller: digits[i],
                      focusNode: focusNodes[i],
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        color: KimchiColors.ink,
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        filled: true,
                        fillColor: KimchiColors.surface,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 18,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(KimchiRadius.x2l),
                          borderSide: BorderSide(
                            color: digits[i].text.isNotEmpty
                                ? KimchiColors.primary
                                : KimchiColors.sandStrong,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(KimchiRadius.x2l),
                          borderSide: const BorderSide(
                            color: KimchiColors.primary,
                          ),
                        ),
                      ),
                      onChanged: (v) => onDigit(i, v),
                    ),
                  ),
                ),
            ],
          ),
          if (verifying) ...[
            const SizedBox(height: 12),
            Text(
              '${t('client.checkout.payVerifying')}…',
              style: const TextStyle(fontSize: 13, color: KimchiColors.inkSoft),
            ),
          ],
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              PressScale(
                onTap: onEditPhone,
                child: Text(
                  t('client.checkout.editPhone'),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: KimchiColors.ink,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
              PressScale(
                onTap: onResend ?? () {},
                child: Text(
                  cooldown > 0
                      ? t('client.onboarding.otp.resendCooldown', {
                          's': cooldown,
                        })
                      : t('client.checkout.resend'),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: onResend == null
                        ? KimchiColors.inkSoft
                        : KimchiColors.primary,
                    decoration: onResend == null
                        ? null
                        : TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _PrimaryCta(
            label: t('client.checkout.verify'),
            enabled: codeLen == 6 && !verifying,
            onTap: onVerify,
          ),
        ],
      ),
    );
  }
}

/// Etape paiement — récap N groupes + UN total prélevé, repère de livraison
/// + cartes de marques OM/Moov + CTA. La ventilation N-commandes est backend
/// (cf. `docs/escrow-multi-restaurant.md`) ; ici un seul règlement simulé.
class _VerifiedStep extends StatelessWidget {
  const _VerifiedStep({
    required this.landmark,
    required this.summary,
    required this.provider,
    required this.onSelectProvider,
    required this.onPay,
  });

  final String? landmark;
  final MultiRestaurantCheckoutSummary summary;
  final _Provider? provider;
  final ValueChanged<_Provider> onSelectProvider;
  final VoidCallback onPay;

  static const _brands = {
    _Provider.orange: (Color(0xFFFF7900), 'OM'),
    _Provider.moov: (Color(0xFF0072C6), 'Moov'),
  };

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Banniere verifiee + livraison deja confirmee (gate panier).
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: KimchiColors.success.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(KimchiRadius.x2l),
              border: Border.all(
                color: KimchiColors.success.withValues(alpha: 0.30),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  LucideIcons.badgeCheck,
                  size: 18,
                  color: KimchiColors.success,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    t('client.checkout.verified'),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: KimchiColors.success,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(t('client.checkout.deliveryTitle'), style: KimchiTheme.h2),
          const SizedBox(height: 8),
          if (landmark != null && landmark!.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: KimchiColors.surface,
                borderRadius: BorderRadius.circular(KimchiRadius.x2l),
                border: Border.all(color: KimchiColors.sandStrong),
              ),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.mapPin,
                    size: 18,
                    color: KimchiColors.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      landmark!,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: KimchiColors.ink,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            Text(t('client.checkout.noOrderYet'), style: KimchiTheme.caption),
          const SizedBox(height: 20),

          Text(t('client.checkout.payTitle'), style: KimchiTheme.h2),
          const SizedBox(height: 12),
          for (final entry in _brands.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ProviderCard(
                provider: entry.key,
                brand: entry.value,
                selected: provider == entry.key,
                onSelect: () => onSelectProvider(entry.key),
              ),
            ),
          Text(t('client.checkout.payChoose'), style: KimchiTheme.caption),
          const SizedBox(height: 20),

          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: KimchiColors.surface,
              borderRadius: BorderRadius.circular(KimchiRadius.x2l),
              border: Border.all(color: KimchiColors.sandStrong),
              boxShadow: KimchiShadows.card,
            ),
            child: Column(
              children: [
                for (final (gi, g) in summary.groups.indexed) ...[
                  if (gi > 0)
                    const Divider(height: 18, color: KimchiColors.sandStrong),
                  _MoneyRow(
                    label:
                        '${g.restaurant.name} (${g.lines.fold(0, (s, l) => s + l.quantity)})',
                    value: formatXof(g.subtotalXof + g.feeXof),
                  ),
                ],
                const Divider(height: 18, color: KimchiColors.sandStrong),
                _MoneyRow(
                  label: t('client.cart.subtotal'),
                  value: formatXof(summary.totalFoodXof),
                ),
                _MoneyRow(
                  label: t('client.cart.fee'),
                  value: formatXof(summary.totalDeliveryFeeXof),
                ),
                const Divider(height: 18, color: KimchiColors.sandStrong),
                _MoneyRow(
                  label: t('client.cart.total'),
                  value: formatXof(summary.grandTotalXof),
                  bold: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _PrimaryCta(
            label: t('client.checkout.payCta', {
              'total': formatXof(summary.grandTotalXof),
            }),
            enabled: provider != null,
            onTap: onPay,
          ),
        ],
      ),
    );
  }
}

class _MoneyRow extends StatelessWidget {
  const _MoneyRow({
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
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
            color: bold ? KimchiColors.ink : KimchiColors.inkSoft,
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

class _ProviderCard extends StatelessWidget {
  const _ProviderCard({
    required this.provider,
    required this.brand,
    required this.selected,
    required this.onSelect,
  });

  final _Provider provider;
  final (Color, String) brand;
  final bool selected;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final (bg, monogram) = brand;
    return PressScale(
      onTap: onSelect,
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
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
              child: Center(
                child: Text(
                  monogram,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Text(
              provider == _Provider.orange
                  ? t('client.checkout.orange')
                  : t('client.checkout.moov'),
              style: KimchiTheme.body.copyWith(fontWeight: FontWeight.w600),
            ),
            const Spacer(),
            Icon(
              LucideIcons.shieldCheck,
              size: 14,
              color: KimchiColors.inkSoft,
            ),
            const SizedBox(width: 4),
            Text(t('client.checkout.secure'), style: KimchiTheme.caption),
          ],
        ),
      ),
    );
  }
}

/// CTA principal — pilule primary pleine largeur.
class _PrimaryCta extends StatelessWidget {
  const _PrimaryCta({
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

/// Traitement — spinner + libelle honnete, rien n'affirme le succes.
class _ProcessingView extends StatelessWidget {
  const _ProcessingView({required this.providerLabel});

  final String providerLabel;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 48,
            height: 48,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: KimchiColors.primary,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            t('client.checkout.payProcessing', {'provider': providerLabel}),
            style: KimchiTheme.body.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            t('client.checkout.payVerifying'),
            style: KimchiTheme.body.copyWith(color: KimchiColors.inkSoft),
          ),
        ],
      ),
    );
  }
}

/// Succes — pop de confirmation, CTA vers le suivi. La commande existe desormais.
class _SuccessView extends StatelessWidget {
  const _SuccessView({required this.orderIds});

  final List<String> orderIds;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.4, end: 1),
              duration: const Duration(milliseconds: 400),
              curve: Curves.elasticOut,
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: Container(
                width: 80,
                height: 80,
                decoration: const BoxDecoration(
                  color: KimchiColors.success,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  LucideIcons.check,
                  size: 44,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(t('client.checkout.payConfirmed'), style: KimchiTheme.h2),
            if (orderIds.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final id in orderIds)
                Text(
                  t('client.checkout.payReference', {'ref': id}),
                  textAlign: TextAlign.center,
                  style: KimchiTheme.caption,
                ),
            ],
            const SizedBox(height: 8),
            Text(
              t('client.checkout.escrowHint'),
              textAlign: TextAlign.center,
              style: KimchiTheme.body.copyWith(color: KimchiColors.inkSoft),
            ),
            const SizedBox(height: 32),
            _PrimaryCta(
              label: t('client.checkout.track'),
              enabled: true,
              onTap: () {
                final nav = Navigator.of(context, rootNavigator: true);
                openTab(context, ShellCubit.tabOrders);
                // Ferme checkout + panier pour atterrir sur l'onglet Commandes.
                nav.popUntil((route) => route.isFirst);
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Echec — le panier est garde, on peut reessayer ou changer de fournisseur.
class _FailedView extends StatelessWidget {
  const _FailedView({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              LucideIcons.alertCircle,
              size: 48,
              color: KimchiColors.primary,
            ),
            const SizedBox(height: 16),
            Text(t('client.checkout.payFailed'), style: KimchiTheme.h2),
            const SizedBox(height: 8),
            Text(
              '${t('client.checkout.payNoOrder')}\n${t('client.checkout.payCartKept')}',
              textAlign: TextAlign.center,
              style: KimchiTheme.body.copyWith(color: KimchiColors.inkSoft),
            ),
            const SizedBox(height: 24),
            _PrimaryCta(
              label: t('client.checkout.payRetry'),
              enabled: true,
              onTap: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}
