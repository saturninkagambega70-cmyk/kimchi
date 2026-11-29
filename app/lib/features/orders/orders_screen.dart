import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/theme/kimchi_icons.dart';

import '../../core/data/catalog.dart';
import '../../core/i18n/i18n.dart';
import '../../core/layout/kimchi_layout.dart';
import '../checkout/presentation/bloc/delivery_cubit.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/money.dart';
import '../../injection.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/press_scale.dart';
import '../../widgets/stagger.dart';
import '../cart/cart.dart';
import '../cart/cart_editor.dart';
import 'order_detail_screen.dart';
import 'presentation/bloc/orders_bloc.dart';
import 'presentation/bloc/order_detail_bloc.dart';
import 'presentation/order_view_adapters.dart';
import 'widgets/order_views.dart';

/// Commandes en 2 étapes quand le panier est rempli : 1. édition (ajouter /
/// enlever / supprimer), 2. récapitulatif final + commande. Puis historique.
/// Panier vide et aucun historique : empty state honnête.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  /// 1 = édition du panier, 2 = récapitulatif avant commande.
  int _step = 1;

  @override
  Widget build(BuildContext context) {
    final ordersState = context.watch<OrdersBloc>().state;
    final orders = ordersState.orders;
    final cart = context.watch<CartCubit>().state;
    final hasCart = cart.isNotEmpty;

    // État vide seulement après une réponse serveur vide : pendant le
    // chargement et en échec, on affiche plutôt loading / erreur + retry (F7).
    if (!hasCart && ordersState.isEmpty) {
      return SafeArea(
        top: true,
        bottom: false,
        child: Center(
          child: EmptyState(
            icon: LucideIcons.receipt,
            title: t('client.orders.empty'),
          ),
        ),
      );
    }
    // Panier vidé pendant l'édition : retour à l'étape 1.
    final step = hasCart ? _step : 1;

    // SafeArea haute : sans AppBar globale sur cet onglet, le contenu ne
    // doit pas remonter sous la barre d'etat du telephone.
    return SafeArea(
      top: true,
      bottom: false,
      child: SingleChildScrollView(
        padding: KimchiLayout.pagePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t('client.orders.title'),
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: KimchiColors.ink,
              ),
            ),
            const SizedBox(height: 16),

            // ── Panier en 2 étapes (sans chrome : édition puis récap) ────
            if (hasCart) ...[
              if (step == 1)
                CartLinesEditor(
                  ctaLabel: t('client.cart.continue'),
                  onContinue: () => setState(() => _step = 2),
                )
              else
                _RecapCard(onEdit: () => setState(() => _step = 1)),
              const SizedBox(height: 24),
            ],

            // ── Historique ─────────────────────────────────────────────────
            if (ordersState.status == OrdersStatus.loading && orders.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: CircularProgressIndicator(color: KimchiColors.primary),
                ),
              )
            else if (ordersState.status == OrdersStatus.failure &&
                orders.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  children: [
                    Text(t('auth.errors.server'), style: KimchiTheme.caption),
                    const SizedBox(height: 12),
                    PressScale(
                      onTap: () => context.read<OrdersBloc>().add(
                        const OrdersRefreshed(),
                      ),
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
              )
            else if (orders.isNotEmpty) ...[
              Text(t('account.history'), style: KimchiTheme.h2),
              const SizedBox(height: 12),
              for (final (i, order) in orders.indexed)
                Stagger(
                  index: i,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: PressScale(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => BlocProvider<OrderDetailBloc>(
                            create: (_) =>
                                sl<OrderDetailBloc>()
                                  ..add(OrderDetailOpened(order.id)),
                            child: OrderDetailScreen(orderId: order.id),
                          ),
                        ),
                      ),
                      child: Container(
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
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    order.restaurantName,
                                    style: KimchiTheme.body.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  formatXof(order.totalXof),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: KimchiColors.primary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${_fmt(order.placedAt)} · ${t('client.orders.held')}',
                              style: KimchiTheme.caption,
                            ),
                            const SizedBox(height: 10),
                            OrderStatusBadge(status: order.status.legacyStatus),
                            const SizedBox(height: 10),
                            Text(
                              '${t('client.orders.food')} ${formatXof(order.subtotalXof)} · ${t('client.orders.fee')} ${formatXof(order.deliveryFeeXof)}',
                              style: KimchiTheme.caption,
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: KimchiColors.success.withValues(
                                  alpha: 0.10,
                                ),
                                borderRadius: BorderRadius.circular(
                                  KimchiRadius.lg,
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(
                                    LucideIcons.shieldCheck,
                                    size: 14,
                                    color: KimchiColors.success,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      t('client.orders.escrow', {
                                        'total': formatXof(order.totalXof),
                                      }),
                                      style: KimchiTheme.caption.copyWith(
                                        fontWeight: FontWeight.w500,
                                        color: KimchiColors.success,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  static String _fmt(DateTime at) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(at.day)}/${two(at.month)}/${at.year} ${two(at.hour)}:${two(at.minute)}';
  }
}

/// Étape 2 — récapitulatif final : lignes, sous-total, Commander (gate
/// partagé via [continueFromCart]), retour Modifier vers l'étape 1.
class _RecapCard extends StatelessWidget {
  const _RecapCard({required this.onEdit});

  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartCubit>().state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                t('client.orders.activeCart'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KimchiTheme.h2,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: KimchiColors.primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                cart.itemCount == 1
                    ? t('client.orders.cartItemOne')
                    : t('client.orders.cartItemMany', {
                        'count': cart.itemCount,
                      }),
                style: KimchiTheme.badge.copyWith(
                  color: KimchiColors.primary,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: KimchiColors.surface,
            borderRadius: BorderRadius.circular(KimchiRadius.x2l),
            border: Border.all(color: KimchiColors.sandStrong),
            boxShadow: KimchiShadows.card,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (gi, id) in cart.restaurantIds.indexed) ...[
                if (gi > 0)
                  const Divider(height: 24, color: KimchiColors.sandStrong),
                _RecapGroup(restaurantId: id),
              ],
              const Divider(height: 16, color: KimchiColors.sandStrong),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      t('client.cart.total'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: KimchiColors.ink,
                      ),
                    ),
                  ),
                  Text(
                    formatXof(cart.subtotalXof),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: KimchiColors.ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _PayCta(),
              const SizedBox(height: 8),
              PressScale(
                onTap: onEdit,
                child: Text(
                  t('client.orders.editCart'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: KimchiColors.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// CTA unique du récap : « Payer la commande (X) » avec X = aliments + fees
/// SSI les fees sont calculées (pin connu) ; sinon aliments seuls + mention.
/// Jamais de fee inventée.
class _PayCta extends StatelessWidget {
  const _PayCta();

  @override
  Widget build(BuildContext context) {
    final delivery = context.watch<DeliveryCubit>().state;
    final cart = context.watch<CartCubit>().state;
    final feesKnown =
        delivery.pin != null &&
        cart.restaurantIds.every((id) => delivery.decisions.containsKey(id));
    final total =
        cart.subtotalXof +
        cart.restaurantIds.fold<int>(0, (sum, id) => sum + delivery.feeFor(id));
    final label = feesKnown
        ? t('client.orders.payOrder', {'total': formatXof(total)})
        : t('client.orders.payFoodOnly', {
            'total': formatXof(cart.subtotalXof),
          });
    return PressScale(
      onTap: () => continueFromCart(context),
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: KimchiColors.primary,
          borderRadius: BorderRadius.circular(999),
          boxShadow: KimchiShadows.card,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.max,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              LucideIcons.shoppingBag,
              size: 16,
              color: KimchiColors.ivory,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: KimchiColors.ivory,
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              LucideIcons.arrowRight,
              size: 16,
              color: KimchiColors.ivory,
            ),
          ],
        ),
      ),
    );
  }
}

/// Bloc récap d'un restaurant : nom + lignes + sous-total + fee du groupe.
class _RecapGroup extends StatelessWidget {
  const _RecapGroup({required this.restaurantId});

  final String restaurantId;

  @override
  Widget build(BuildContext context) {
    final delivery = context.watch<DeliveryCubit>().state;
    final cart = context.watch<CartCubit>().state;
    final restaurant = Catalog.restaurantById(restaurantId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          restaurant?.name ?? '',
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: KimchiColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        for (final line in cart.linesByRestaurant(restaurantId))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${line.quantity} × ${line.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: KimchiColors.inkSoft,
                    ),
                  ),
                ),
                Text(
                  formatXof(line.totalXof),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: KimchiColors.ink,
                  ),
                ),
              ],
            ),
          ),
        Row(
          children: [
            Expanded(
              child: Text(
                t('client.cart.subtotal'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  color: KimchiColors.inkSoft,
                ),
              ),
            ),
            Text(
              formatXof(cart.subtotalXofByRestaurant(restaurantId)),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: KimchiColors.ink,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: Text(
                t('client.cart.fee'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  color: KimchiColors.inkSoft,
                ),
              ),
            ),
            Text(
              formatXof(delivery.feeFor(restaurantId)),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: KimchiColors.ink,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
