import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/errors.dart';
import '../../domain/entities/order.dart';
import '../../domain/repositories/orders_repository.dart';

sealed class OrdersEvent extends Equatable {
  const OrdersEvent();

  @override
  List<Object?> get props => [];
}

final class OrdersStarted extends OrdersEvent {
  const OrdersStarted({this.page = 1, this.limit = 20});

  final int page;
  final int limit;

  @override
  List<Object?> get props => [page, limit];
}

final class OrdersRefreshed extends OrdersEvent {
  const OrdersRefreshed();
}

/// Tick silencieux du polling : aucun loading, aucune valeur intermédiaire.
final class OrdersPolled extends OrdersEvent {
  const OrdersPolled();
}

final class OrdersPageRequested extends OrdersEvent {
  const OrdersPageRequested(this.page);

  final int page;

  @override
  List<Object?> get props => [page];
}

enum OrdersStatus { initial, loading, content, failure, signInRequired }

final class OrdersState extends Equatable {
  const OrdersState({
    this.status = OrdersStatus.initial,
    this.orders = const <Order>[],
    this.page = 1,
    this.limit = 20,
    this.total = 0,
    this.failure,
  });

  final OrdersStatus status;
  final List<Order> orders;
  final int page;
  final int limit;
  final int total;
  final Failure? failure;

  bool get isEmpty => status == OrdersStatus.content && orders.isEmpty;
  bool get hasMore => page * limit < total;

  @override
  List<Object?> get props => [status, orders, page, limit, total, failure];
}

/// Liste des commandes : GET `/orders` avec pagination + polling.
/// Le timer est annulé dans [close] : aucune fuite quand l'onglet est quitté.
class OrdersBloc extends Bloc<OrdersEvent, OrdersState> {
  OrdersBloc({
    required this.repository,
    this.pollInterval = const Duration(seconds: 12),
    this.isAuthenticated,
    this.onSessionExpired,
  }) : super(const OrdersState()) {
    on<OrdersStarted>(_onStarted);
    on<OrdersRefreshed>(_onRefreshed);
    on<OrdersPolled>(_onPolled);
    on<OrdersPageRequested>(_onPageRequested);
  }

  final OrdersRepository repository;
  final Duration pollInterval;

  /// Gate optionnel injecté par le composition root : un invité ne lance
  /// jamais de `GET /orders` voué à un 401. Les tests qui construisent le bloc
  /// sans ce predicate gardent le comportement historique.
  final bool Function()? isAuthenticated;

  /// Un 401 signifie que le refresh a échoué et que les tokens ont été effacés
  /// par l'intercepteur. On prévient AuthBloc pour que le CTA « Se connecter »
  /// ne soit pas renvoyé vers /orders par le guard du routeur.
  final void Function()? onSessionExpired;
  Timer? _pollTimer;
  int _page = 1;
  int _limit = 20;

  Future<void> _onStarted(
    OrdersStarted event,
    Emitter<OrdersState> emit,
  ) async {
    _page = event.page;
    _limit = event.limit;
    await _load(emit, showLoading: true);
    if (state.status != OrdersStatus.signInRequired) _startPolling();
  }

  Future<void> _onRefreshed(
    OrdersRefreshed event,
    Emitter<OrdersState> emit,
  ) async {
    await _load(emit, showLoading: true);
  }

  Future<void> _onPolled(OrdersPolled event, Emitter<OrdersState> emit) async {
    // Rafraîchissement silencieux : la liste reste affichée pendant l'appel.
    await _load(emit, showLoading: false);
  }

  Future<void> _onPageRequested(
    OrdersPageRequested event,
    Emitter<OrdersState> emit,
  ) async {
    if (event.page < 1 || event.page == _page) return;
    _page = event.page;
    await _load(emit, showLoading: true);
  }

  Future<void> _load(
    Emitter<OrdersState> emit, {
    required bool showLoading,
  }) async {
    // Invité connu : aucun appel réseau, aucun loading, aucun retry infini.
    if (isAuthenticated != null && !isAuthenticated!()) {
      _pollTimer?.cancel();
      emit(
        OrdersState(
          status: OrdersStatus.signInRequired,
          orders: state.orders,
          page: _page,
          limit: _limit,
          total: state.total,
        ),
      );
      return;
    }
    if (showLoading) {
      emit(
        OrdersState(
          status: OrdersStatus.loading,
          orders: state.orders,
          page: _page,
          limit: _limit,
          total: state.total,
        ),
      );
    }
    final result = await repository.listOrders(page: _page, limit: _limit);
    if (isClosed) return;
    result.when(
      success: (page) => emit(
        OrdersState(
          status: OrdersStatus.content,
          orders: page.items,
          page: page.page,
          limit: page.limit,
          total: page.total,
        ),
      ),
      failure: (failure) {
        // 401 : session invalide. On cesse le polling et on propose la
        // connexion au lieu d'un faux « service indisponible » + retry.
        final needsSignIn = failure is AuthFailure;
        if (needsSignIn) {
          _pollTimer?.cancel();
          onSessionExpired?.call();
        }
        emit(
          OrdersState(
            status: needsSignIn
                ? OrdersStatus.signInRequired
                : (state.orders.isEmpty
                      ? OrdersStatus.failure
                      : OrdersStatus.content),
            orders: state.orders,
            page: _page,
            limit: _limit,
            total: state.total,
            failure: failure,
          ),
        );
      },
    );
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(pollInterval, (_) {
      if (!isClosed) add(const OrdersPolled());
    });
  }

  @override
  Future<void> close() {
    _pollTimer?.cancel();
    _pollTimer = null;
    return super.close();
  }
}
