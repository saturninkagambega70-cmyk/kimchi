import 'package:flutter/material.dart';
import '../../../../core/theme/kimchi_icons.dart';

import '../../../../core/i18n/i18n.dart';
import '../../../../core/models/models.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/money.dart';

/// Vues de commande partagees — portage de `components/order/*` du web :
/// status-badge.tsx, checkpoint-timeline.tsx, order-money.tsx (SecuredMoney).

/// Puce de statut — verite serveur affichee telle quelle (FR-08).
class OrderStatusBadge extends StatelessWidget {
  const OrderStatusBadge({super.key, required this.status});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final done = status == OrderStatus.delivered;
    final active = status.fundsHeld && !done;
    final color = done
        ? KimchiColors.success
        : active
        ? KimchiColors.primary
        : KimchiColors.inkSoft;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        t(status.labelKey),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

/// Etape de la timeline — horodatage serveur, libelle, etat honnete : une etape
/// qui n'est pas arrivee n'est simplement pas la (pas de carte, pas d'ETA).
class _TimelineEntry {
  const _TimelineEntry({required this.label, this.at});

  final String label;
  final DateTime? at;
}

/// Timeline des checkpoints — portage de `checkpoint-timeline.tsx`.
class CheckpointTimeline extends StatelessWidget {
  const CheckpointTimeline({super.key, required this.order});

  final OrderModel order;

  List<_TimelineEntry> get _entries => [
    _TimelineEntry(
      label: t('order.timeline.accepted'),
      at: order[OrderStatus.accepted],
    ),
    _TimelineEntry(
      label: t('order.timeline.preparing'),
      at: order[OrderStatus.preparing],
    ),
    _TimelineEntry(
      label: t('order.timeline.ready'),
      at: order[OrderStatus.ready],
    ),
    if (order.paymentMode != PaymentMode.pickup)
      _TimelineEntry(
        label: t('order.timeline.en_route'),
        at: order[OrderStatus.onTheWay],
      ),
    _TimelineEntry(
      label: order.paymentMode == PaymentMode.pickup
          ? t('order.timeline.collected')
          : t('order.timeline.delivered'),
      at: order[OrderStatus.delivered],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final entries = _entries;
    return Container(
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
            t('order.timeline.title'),
            style: KimchiTheme.h2.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 4),
          Text(t('order.timeline.note'), style: KimchiTheme.caption),
          const SizedBox(height: 16),
          for (final (i, entry) in entries.indexed)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Colonne point + trait.
                  SizedBox(
                    width: 20,
                    child: Column(
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          margin: const EdgeInsets.only(top: 3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: entry.at != null
                                ? KimchiColors.primary
                                : KimchiColors.sandStrong,
                          ),
                        ),
                        if (i < entries.length - 1)
                          Expanded(
                            child: Container(
                              width: 2,
                              color: entries[i + 1].at != null
                                  ? KimchiColors.primary.withValues(alpha: 0.5)
                                  : KimchiColors.sandStrong,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        bottom: i == entries.length - 1 ? 0 : 16,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.label,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: entry.at != null
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: entry.at != null
                                  ? KimchiColors.ink
                                  : KimchiColors.inkSoft,
                            ),
                          ),
                          if (entry.at != null)
                            Text(
                              _formatServerDateTime(entry.at!),
                              style: KimchiTheme.caption,
                            )
                          else
                            Text(
                              t('order.timeline.pending'),
                              style: KimchiTheme.caption,
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Horodatage serveur formate en fr-FR (UTC+0 Ouagadougou, format.ts web).
  static String _formatServerDateTime(DateTime at) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(at.day)}/${two(at.month)}/${at.year} ${two(at.hour)}:${two(at.minute)}';
  }
}

/// SecuredMoney — ou se tient le total escrow ; ne revendique jamais un
/// versement (BR-05, honnetete PRD). Portage de order-money.tsx.
class SecuredMoney extends StatelessWidget {
  const SecuredMoney({
    super.key,
    required this.totalXof,
    required this.awaitingCourier,
  });

  final int totalXof;
  final bool awaitingCourier;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: KimchiColors.success.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(KimchiRadius.x2l),
        border: Border.all(color: KimchiColors.success.withValues(alpha: 0.30)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            LucideIcons.shieldCheck,
            size: 16,
            color: KimchiColors.success,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  awaitingCourier
                      ? t('order.secured.awaitingCourier')
                      : t('order.secured.held', {'total': formatXof(totalXof)}),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: KimchiColors.success,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  awaitingCourier
                      ? t('order.secured.awaitingCourierHint')
                      : t('order.secured.heldHint'),
                  style: KimchiTheme.caption.copyWith(
                    color: KimchiColors.success,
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
