import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/i18n/i18n.dart';
import '../../../../core/layout/kimchi_layout.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/kimchi_icons.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/money.dart';
import '../../../../widgets/empty_state.dart';
import '../../../../widgets/press_scale.dart';
import '../../../../widgets/stagger.dart';
import '../../../../app/navigation.dart';
import '../../../../injection.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../orders/domain/entities/order.dart';
import '../bloc/restaurant_menu_bloc.dart';
import '../bloc/restaurant_space_bloc.dart';
import '../widgets/order_customer_info.dart';
import '../widgets/restaurant_operation_controls.dart';
import 'restaurant_menu_screen.dart';

/// Espace restaurant : réglages réels de son restaurant + file des commandes.
/// Le bloc est fourni par le routeur via `BlocProvider`; l'écran ne fait que
/// lire son état et envoyer des événements.
class RestaurantSpaceScreen extends StatefulWidget {
  const RestaurantSpaceScreen({super.key});

  @override
  State<RestaurantSpaceScreen> createState() => _RestaurantSpaceScreenState();
}

class _RestaurantSpaceScreenState extends State<RestaurantSpaceScreen> {
  @override
  void initState() {
    super.initState();
    final bloc = BlocProvider.of<RestaurantSpaceBloc>(context);
    if (bloc.state.status == RestaurantSpaceStatus.initial) {
      bloc.add(const RestaurantSpaceStarted());
    }
  }

  @override
  Widget build(BuildContext context) {
    final bloc = BlocProvider.of<RestaurantSpaceBloc>(context);
    final state = context.watch<RestaurantSpaceBloc>().state;

    return Scaffold(
      backgroundColor: KimchiColors.backgroundWarm,
      body: SafeArea(
        top: true,
        bottom: false,
        child: KimchiContentFrame(
          backgroundColor: KimchiColors.backgroundWarm,
          child: SingleChildScrollView(
            padding: KimchiLayout.pagePadding(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(t('restaurant.orders.title'), style: KimchiTheme.h2),
                const SizedBox(height: 4),
                Text(
                  t('restaurant.orders.description'),
                  style: KimchiTheme.caption,
                ),
                const SizedBox(height: 12),
                PressScale(
                  onTap: () => _openMenu(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: KimchiColors.surface,
                      borderRadius: BorderRadius.circular(KimchiRadius.x2l),
                      border: Border.all(color: KimchiColors.sandStrong),
                      boxShadow: KimchiShadows.card,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          LucideIcons.utensilsCrossed,
                          size: 18,
                          color: KimchiColors.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t('restaurant.menu.title'),
                                style: KimchiTheme.cardTitle,
                              ),
                              Text(
                                t('restaurant.pro.menuHint'),
                                style: KimchiTheme.caption,
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          LucideIcons.chevronRight,
                          size: 18,
                          color: KimchiColors.inkSoft,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _body(context, bloc, state),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Ouvre le dashboard menu avec le restaurant du compte. Le `restaurantId`
  /// vient du JWT via `AuthBloc` ; aucun champ éditable ne peut le remplacer.
  void _openMenu(BuildContext context) {
    String? restaurantId;
    try {
      restaurantId = context.read<AuthBloc>().state.user?.restaurantId;
    } on Object {
      // Écran isolé sans AuthBloc : on retombe sur l'id fourni au bloc.
    }
    restaurantId ??= context.read<RestaurantSpaceBloc>().restaurantId;
    final id = restaurantId;
    if (id == null || id.isEmpty) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(t('restaurant.menu.errors.notFound'))),
      );
      return;
    }
    pushTakeover<void>(
      context,
      BlocProvider<RestaurantMenuBloc>(
        create: (_) => sl<RestaurantMenuBloc>(),
        child: RestaurantMenuScreen(restaurantId: id),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    RestaurantSpaceBloc bloc,
    RestaurantSpaceState state,
  ) {
    final initialLoading =
        state.status == RestaurantSpaceStatus.initial ||
        (state.status == RestaurantSpaceStatus.loading &&
            state.orders.isEmpty &&
            state.operation == null);
    if (initialLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(
          child: CircularProgressIndicator(color: KimchiColors.primary),
        ),
      );
    }

    if (state.status == RestaurantSpaceStatus.failure && state.orders.isEmpty) {
      return _errorRetry(() => bloc.add(const RestaurantSpaceRefreshed()));
    }

    final children = <Widget>[];
    if (state.failure != null && state.orders.isNotEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _errorRetry(() => bloc.add(const RestaurantSpaceRefreshed())),
        ),
      );
    }

    final operation = state.operation;
    if (operation != null) {
      children.add(
        _operationCard(
          operationName: operation.name,
          acceptingOrders: operation.acceptingOrders,
          acceptingBusy: state.pendingAcceptingOrders,
          minOrderXof: operation.minOrderXof,
          minOrderBusy: state.pendingMinOrderXof,
          onToggleAccepting: () =>
              bloc.add(AcceptingOrdersChanged(!operation.acceptingOrders)),
          onMinOrder: (value) => bloc.add(MinOrderChanged(value)),
        ),
      );
      children.add(const SizedBox(height: 16));
    }

    children.add(
      Row(
        children: [
          Expanded(
            child: Text(
              t('restaurant.orders.count', {
                'count': '${state.pendingDecisionCount}',
              }),
              style: KimchiTheme.caption,
            ),
          ),
          PressScale(
            onTap: () => bloc.add(const RestaurantSpaceRefreshed()),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Text(
                t('admin.overview.refresh'),
                style: KimchiTheme.caption.copyWith(
                  color: KimchiColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
    children.add(const SizedBox(height: 12));

    if (state.isEmpty) {
      children.add(
        EmptyState(
          icon: LucideIcons.receipt,
          title: t('restaurant.orders.empty.title'),
          hint: t('restaurant.orders.empty.hint'),
        ),
      );
    } else {
      for (final (index, order) in state.orders.indexed) {
        children.add(
          Stagger(
            index: index,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _OrderCard(
                order: order,
                busy: state.isOrderPending(order.id),
                onAdvance: () {
                  final next = _nextStatus(order.status);
                  if (next != null) {
                    bloc.add(OrderStatusChanged(order.id, next));
                  }
                },
              ),
            ),
          ),
        );
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }

  Widget _operationCard({
    required String operationName,
    required bool acceptingOrders,
    required bool acceptingBusy,
    required int minOrderXof,
    required bool minOrderBusy,
    required VoidCallback onToggleAccepting,
    required ValueChanged<int> onMinOrder,
  }) {
    return Container(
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
          Row(
            children: [
              Icon(LucideIcons.store, size: 18, color: KimchiColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(operationName, style: KimchiTheme.cardTitle),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: AcceptingOrdersPill(
              value: acceptingOrders,
              busy: acceptingBusy,
              onToggle: onToggleAccepting,
            ),
          ),
          const SizedBox(height: 12),
          MinOrderField(
            initialXof: minOrderXof,
            busy: minOrderBusy,
            onSave: onMinOrder,
          ),
        ],
      ),
    );
  }

  Widget _errorRetry(VoidCallback onRetry) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: KimchiColors.closedChipBg,
        borderRadius: BorderRadius.circular(KimchiRadius.x2l),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t('restaurant.space.error'),
            style: KimchiTheme.body.copyWith(color: KimchiColors.closedChipFg),
          ),
          const SizedBox(height: 8),
          PressScale(
            onTap: onRetry,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                t('auth.retry'),
                style: KimchiTheme.caption.copyWith(
                  color: KimchiColors.closedChipFg,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.busy,
    required this.onAdvance,
  });

  final Order order;
  final bool busy;
  final VoidCallback onAdvance;

  @override
  Widget build(BuildContext context) {
    final next = _nextStatus(order.status);
    return Container(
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
          Row(
            children: [
              Expanded(
                child: Text(
                  t('restaurant.orders.reference', {'ref': order.orderNumber}),
                  style: KimchiTheme.cardTitle,
                ),
              ),
              Text(formatXof(order.totalXof), style: KimchiTheme.price),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            t('restaurant.orders.receivedAt', {
              'at': formatTime(order.placedAt),
            }),
            style: KimchiTheme.caption,
          ),
          // Snapshot du client enregistré par l'API à la commande.
          OrderCustomerInfo(order: order),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: KimchiColors.sand,
                borderRadius: BorderRadius.circular(KimchiRadius.lg),
              ),
              child: Text(
                t(order.status.labelKey),
                style: KimchiTheme.caption.copyWith(
                  color: KimchiColors.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(t('restaurant.orders.total'), style: KimchiTheme.caption),
          const SizedBox(height: 10),
          if (next != null)
            Align(
              alignment: Alignment.centerRight,
              child: PressScale(
                onTap: busy ? () {} : onAdvance,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: busy ? KimchiColors.sand : KimchiColors.primary,
                    borderRadius: BorderRadius.circular(KimchiRadius.lg),
                  ),
                  child: Text(
                    busy
                        ? t('restaurant.orders.actions.saving')
                        : t(_actionLabelKey(next)),
                    style: KimchiTheme.caption.copyWith(
                      color: busy ? KimchiColors.inkSoft : KimchiColors.ivory,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Transitions restaurant autorisées par la machine à états de l'API :
/// placed → accepted → preparing → ready. Aucun statut inventé, aucun
/// checkpoint simulé : le serveur renvoie l'historique réel après le PATCH.
OrderStatus? _nextStatus(OrderStatus status) => switch (status) {
  OrderStatus.placed => OrderStatus.accepted,
  OrderStatus.accepted => OrderStatus.preparing,
  OrderStatus.preparing => OrderStatus.ready,
  _ => null,
};

String _actionLabelKey(OrderStatus next) => switch (next) {
  OrderStatus.accepted => 'restaurant.orders.actions.accept',
  OrderStatus.preparing => 'restaurant.orders.actions.prepare',
  OrderStatus.ready => 'restaurant.orders.actions.ready',
  _ => 'restaurant.orders.actions.saving',
};
