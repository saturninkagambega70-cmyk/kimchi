import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/kimchi_icons.dart';

import '../../../../core/i18n/i18n.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../widgets/empty_state.dart';
import '../../../../widgets/press_scale.dart';
import '../../domain/entities/order.dart';
import '../bloc/order_detail_bloc.dart';
import '../order_view_adapters.dart';
import '../widgets/order_views.dart';
import '../../../../core/utils/dates.dart';

/// Suivi de commande (s07, AC5 / FR-08) — portage de `orders/[id]/page.tsx` :
/// le sentier de checkpoints avec horodatages serveur, l'etat de l'argent et le
/// contenu. Pas de carte, pas de position, pas d'ETA — une etape non survenue
/// n'est simplement pas la. Le prototype fait avancer la verite par timer.
class OrderDetailScreen extends StatelessWidget {
  const OrderDetailScreen({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context) {
    // Le watch fait vivre l'écran : chaque checkpoint serveur est un nouvel
    // état du bloc. Aucun statut n'est simulé côté client.
    final detail = context.watch<OrderDetailBloc>().state;
    final order = detail.order;

    if (detail.status == OrderDetailStatus.loading && order == null) {
      return const Scaffold(
        backgroundColor: KimchiColors.ivory,
        body: Center(
          child: CircularProgressIndicator(color: KimchiColors.primary),
        ),
      );
    }

    if (order == null) {
      return Scaffold(
        backgroundColor: KimchiColors.ivory,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              EmptyState(
                icon: LucideIcons.package,
                title: t('client.orders.detail.notFound'),
              ),
              const SizedBox(height: 12),
              PressScale(
                onTap: () =>
                    context.read<OrderDetailBloc>().add(OrderDetailRefreshed()),
                child: Text(
                  t('auth.retry'),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: KimchiColors.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final status = order.status;
    // Un visiteur suit/annule avec son jeton, mais ne note pas : la note est
    // rattachée à un compte (`POST /orders/:id/rating` exige un JWT).
    final rateable = order.canRate && !detail.isGuest;

    return Scaffold(
      backgroundColor: KimchiColors.ivory,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: IconButton(
            icon: const Icon(
              LucideIcons.arrowLeft,
              size: 20,
              color: KimchiColors.inkSoft,
            ),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header deep — halo primary, restaurant, titre, statut accent.
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: KimchiColors.deep,
                borderRadius: BorderRadius.circular(KimchiRadius.x3l),
                boxShadow: KimchiShadows.lift,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    order.restaurantName.toUpperCase(),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1,
                      color: KimchiColors.ivory.withValues(alpha: 0.70),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    t('client.orders.detail.title'),
                    style: KimchiTheme.h1.copyWith(color: KimchiColors.ivory),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    t('client.orders.detail.placedAt', {
                      'at': formatDateTime(order.placedAt),
                    }),
                    style: TextStyle(
                      fontSize: 12,
                      color: KimchiColors.ivory.withValues(alpha: 0.70),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: KimchiColors.ivory.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      t(status.labelKey),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: KimchiColors.accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            CheckpointTimeline(order: order.toLegacyModel()),
            const SizedBox(height: 20),

            // Fonds rendus/détenus : le bandeau vert n'a plus lieu d'être
            // quand le serveur annule la commande.
            if (status.fundsHeld) ...[
              SecuredMoney(
                totalXof: order.totalXof,
                awaitingCourier: status == OrderStatus.ready,
              ),
              const SizedBox(height: 20),
            ],

            // Contenu de la commande.
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: KimchiColors.surface,
                borderRadius: BorderRadius.circular(KimchiRadius.x2l),
                border: Border.all(color: KimchiColors.sandStrong),
                boxShadow: KimchiShadows.card,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t('client.orders.detail.items'),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: KimchiColors.ink,
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final line in order.items)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text.rich(
                                  TextSpan(
                                    text: '${line.name} ',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: KimchiColors.ink,
                                    ),
                                    children: [
                                      TextSpan(
                                        text: '× ${line.qty}',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: KimchiColors.inkSoft,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Text(
                                formatXof(line.totalXof),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: KimchiColors.ink,
                                ),
                              ),
                            ],
                          ),
                          if (line.note != null)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                '« ${line.note} »',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontStyle: FontStyle.italic,
                                  color: KimchiColors.inkSoft,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  const Divider(height: 20, color: KimchiColors.sandStrong),
                  _MoneyRow(
                    label: t('client.orders.food'),
                    value: formatXof(order.subtotalXof),
                  ),
                  _MoneyRow(
                    label: t('client.orders.fee'),
                    value: formatXof(order.deliveryFeeXof),
                  ),
                  _MoneyRow(
                    label: t('client.cart.total'),
                    value: formatXof(order.totalXof),
                    bold: true,
                  ),
                  if (order.address != null) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(
                          LucideIcons.mapPin,
                          size: 14,
                          color: KimchiColors.success,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${t('client.orders.detail.landmark')} : ${order.address}',
                            style: KimchiTheme.caption,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            // Annulation réelle : uniquement tant que le serveur est à `placed`.
            if (order.canCancel) ...[
              const SizedBox(height: 20),
              PressScale(
                onTap: detail.actionStatus == OrderActionStatus.working
                    ? () {}
                    : () => context.read<OrderDetailBloc>().add(
                        const OrderCancelled(),
                      ),
                child: Center(
                  child: Text(
                    t('client.address.cancel'),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: KimchiColors.primary,
                    ),
                  ),
                ),
              ),
            ],
            if (detail.actionFailure != null) ...[
              const SizedBox(height: 10),
              Center(
                child: Text(
                  t('auth.errors.server'),
                  style: KimchiTheme.caption,
                ),
              ),
            ],
            if (rateable) ...[
              const SizedBox(height: 20),
              _RatingCard(
                busy: detail.actionStatus == OrderActionStatus.working,
                onRate: (score) => context.read<OrderDetailBloc>().add(
                  OrderRated(score: score),
                ),
              ),
            ],
          ],
        ),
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: bold ? 14 : 12,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                color: bold ? KimchiColors.ink : KimchiColors.inkSoft,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: bold ? 14 : 12,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w400,
              color: bold ? KimchiColors.primary : KimchiColors.inkSoft,
            ),
          ),
        ],
      ),
    );
  }
}

/// Retour d'experience (s17) — visible une fois livrée. L'envoi passe par
/// `OrderDetailBloc` : la note n'est affichée comme envoyée qu'après 201 API.
class _RatingCard extends StatefulWidget {
  const _RatingCard({required this.busy, required this.onRate});

  final bool busy;
  final ValueChanged<int> onRate;

  @override
  State<_RatingCard> createState() => _RatingCardState();
}

class _RatingCardState extends State<_RatingCard> {
  int _stars = 0;
  bool _sent = false;

  @override
  Widget build(BuildContext context) {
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
          Text(
            t('client.orders.rate.title'),
            style: KimchiTheme.h2.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  icon: Icon(
                    i <= _stars ? LucideIcons.star : LucideIcons.star,
                    color: KimchiColors.accent,
                    size: 30,
                  ),
                  onPressed: _sent || widget.busy
                      ? null
                      : () => setState(() => _stars = i),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _sent
                ? t('client.orders.rate.thanks')
                : t('client.orders.rate.choose'),
            style: KimchiTheme.caption,
          ),
          const SizedBox(height: 12),
          if (!_sent)
            TextButton(
              onPressed: _stars == 0 || widget.busy
                  ? null
                  : () {
                      widget.onRate(_stars);
                      setState(() => _sent = true);
                    },
              child: Text(
                t('client.orders.rate.submit'),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: KimchiColors.primary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
