import 'package:flutter/material.dart';
import '../../core/theme/kimchi_icons.dart';
import 'package:provider/provider.dart';

import '../../core/i18n/i18n.dart';
import '../../core/models/models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/money.dart';
import '../../widgets/empty_state.dart';
import 'widgets/order_views.dart';

/// Suivi de commande (s07, AC5 / FR-08) — portage de `orders/[id]/page.tsx` :
/// le sentier de checkpoints avec horodatages serveur, l'etat de l'argent et le
/// contenu. Pas de carte, pas de position, pas d'ETA — une etape non survenue
/// n'est simplement pas la. Le prototype fait avancer la verite par timer.
class OrderDetailScreen extends StatelessWidget {
  const OrderDetailScreen({super.key, required this.orderId});

  final String orderId;

  static String _fmt(DateTime at) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(at.day)}/${two(at.month)}/${at.year} ${two(at.hour)}:${two(at.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    // Le watch fait vivre l'ecran : chaque checkpoint simule notifie.
    final state = context.watch<AppState>();
    final order = state.orderById(orderId);

    if (order == null) {
      return Scaffold(
        backgroundColor: KimchiColors.ivory,
        body: Center(
          child: EmptyState(
            icon: LucideIcons.package,
            title: t('client.orders.detail.notFound'),
          ),
        ),
      );
    }

    final status = order.status;
    final rateable = status == OrderStatus.delivered;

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
                      'at': _fmt(order.placedAt),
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

            CheckpointTimeline(order: order),
            const SizedBox(height: 20),

            SecuredMoney(
              totalXof: order.totalXof,
              awaitingCourier: status == OrderStatus.ready,
            ),
            const SizedBox(height: 20),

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
                  for (final line in order.lines)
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
                                        text: '× ${line.quantity}',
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
                  if (order.addressHint != null) ...[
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
                            '${t('client.orders.detail.landmark')} : ${order.addressHint}',
                            style: KimchiTheme.caption,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            if (rateable) ...[const SizedBox(height: 20), _RatingCard()],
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

/// Retour d'experience (s17) — visible une fois livree.
class _RatingCard extends StatefulWidget {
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
                  onPressed: _sent ? null : () => setState(() => _stars = i),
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
              onPressed: _stars == 0
                  ? null
                  : () => setState(() => _sent = true),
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
