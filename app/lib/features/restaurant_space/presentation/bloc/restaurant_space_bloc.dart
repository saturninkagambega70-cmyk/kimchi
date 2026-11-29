import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/errors.dart';
import '../../../orders/domain/entities/order.dart';
import '../../domain/entities/restaurant_operation.dart';
import '../../domain/repositories/restaurant_space_repository.dart';
import 'restaurant_space_event.dart';
import 'restaurant_space_state.dart';

export 'restaurant_space_event.dart';
export 'restaurant_space_state.dart';

/// File des commandes et réglages de l'espace restaurant.
///
/// Les transitions de statut sont optimistes (retour visuel immédiat) avec
/// rollback sur échec ; la valeur définitive est toujours celle renvoyée par
/// l'API, qui reste la seule source des checkpoints réels.
class RestaurantSpaceBloc
    extends Bloc<RestaurantSpaceEvent, RestaurantSpaceState> {
  RestaurantSpaceBloc({required this.repository, this.restaurantId})
    : _activeRestaurantId = restaurantId,
      super(const RestaurantSpaceState()) {
    on<RestaurantSpaceStarted>(_onStarted);
    on<RestaurantSpaceRefreshed>(_onRefreshed);
    on<OrderStatusChanged>(_onOrderStatusChanged);
    on<AcceptingOrdersChanged>(_onAcceptingOrdersChanged);
    on<MinOrderChanged>(_onMinOrderChanged);
  }

  final RestaurantSpaceRepository repository;

  /// Identifiant du restaurant attaché au compte (fourni à la construction).
  final String? restaurantId;

  String? _activeRestaurantId;

  static const _missingRestaurant = ServerFailure(
    'restaurant_id_missing',
    code: 'restaurant_id_missing',
  );

  Future<void> _onStarted(
    RestaurantSpaceStarted event,
    Emitter<RestaurantSpaceState> emit,
  ) async {
    if (event.restaurantId != null) _activeRestaurantId = event.restaurantId;
    _activeRestaurantId ??= restaurantId;
    await _load(emit);
  }

  Future<void> _onRefreshed(
    RestaurantSpaceRefreshed event,
    Emitter<RestaurantSpaceState> emit,
  ) async {
    await _load(emit);
  }

  Future<void> _load(
    Emitter<RestaurantSpaceState> emit, {
    bool showLoading = true,
  }) async {
    if (showLoading) {
      emit(state.copyWith(status: RestaurantSpaceStatus.loading));
    }

    final result = await repository.orders(restaurantId: _activeRestaurantId);
    if (isClosed) return;

    OrderPage? page;
    Failure? ordersFailure;
    switch (result) {
      case Success<OrderPage, Failure>(:final value):
        page = value;
      case FailureResult<OrderPage, Failure>(:final failure):
        ordersFailure = failure;
    }

    if (page == null) {
      emit(
        RestaurantSpaceState(
          status: state.orders.isEmpty
              ? RestaurantSpaceStatus.failure
              : RestaurantSpaceStatus.content,
          orders: state.orders,
          operation: state.operation,
          failure: ordersFailure,
          pendingOrderIds: state.pendingOrderIds,
          pendingAcceptingOrders: state.pendingAcceptingOrders,
          pendingMinOrderXof: state.pendingMinOrderXof,
        ),
      );
      return;
    }

    // Les réglages ne bloquent pas la file : si leur lecture échoue, on garde
    // les commandes affichées et on signale l'erreur séparément.
    RestaurantOperation? operation = state.operation;
    Failure? operationFailure;
    final id = _activeRestaurantId;
    if (id != null) {
      final settings = await repository.operation(id);
      if (isClosed) return;
      switch (settings) {
        case Success<RestaurantOperation, Failure>(:final value):
          operation = value;
        case FailureResult<RestaurantOperation, Failure>(:final failure):
          operationFailure = failure;
      }
    }

    emit(
      RestaurantSpaceState(
        status: RestaurantSpaceStatus.content,
        orders: page.items,
        operation: operation,
        failure: operationFailure,
        pendingOrderIds: state.pendingOrderIds,
        pendingAcceptingOrders: state.pendingAcceptingOrders,
        pendingMinOrderXof: state.pendingMinOrderXof,
      ),
    );
  }

  Future<void> _onOrderStatusChanged(
    OrderStatusChanged event,
    Emitter<RestaurantSpaceState> emit,
  ) async {
    if (state.isOrderPending(event.orderId)) return;
    final previousOrders = state.orders;
    final previous = previousOrders
        .where((order) => order.id == event.orderId)
        .toList();
    if (previous.isEmpty) return;

    emit(
      state.copyWith(
        orders: [
          for (final order in previousOrders)
            if (order.id == event.orderId)
              order.copyWithStatus(event.status)
            else
              order,
        ],
        pendingOrderIds: {...state.pendingOrderIds, event.orderId},
        clearFailure: true,
      ),
    );

    final result = await repository.transitionStatus(
      event.orderId,
      event.status,
    );
    if (isClosed) return;

    switch (result) {
      case Success<Order, Failure>(:final value):
        emit(
          state.copyWith(
            orders: [
              for (final order in state.orders)
                if (order.id == event.orderId) value else order,
            ],
            pendingOrderIds: _withoutPending(event.orderId),
          ),
        );
      case FailureResult<Order, Failure>(:final failure):
        emit(
          state.copyWith(
            orders: previousOrders,
            pendingOrderIds: _withoutPending(event.orderId),
            failure: failure,
          ),
        );
    }
  }

  Future<void> _onAcceptingOrdersChanged(
    AcceptingOrdersChanged event,
    Emitter<RestaurantSpaceState> emit,
  ) async {
    final id = _activeRestaurantId;
    final previous = state.operation;
    if (id == null || previous == null) {
      emit(state.copyWith(failure: _missingRestaurant));
      return;
    }

    emit(
      state.copyWith(
        operation: previous.copyWith(acceptingOrders: event.value),
        pendingAcceptingOrders: true,
        clearFailure: true,
      ),
    );

    final result = await repository.setAcceptingOrders(id, event.value);
    if (isClosed) return;

    switch (result) {
      case Success<RestaurantOperation, Failure>(:final value):
        emit(state.copyWith(operation: value, pendingAcceptingOrders: false));
      case FailureResult<RestaurantOperation, Failure>(:final failure):
        emit(
          state.copyWith(
            operation: previous,
            pendingAcceptingOrders: false,
            failure: failure,
          ),
        );
    }
  }

  Future<void> _onMinOrderChanged(
    MinOrderChanged event,
    Emitter<RestaurantSpaceState> emit,
  ) async {
    final id = _activeRestaurantId;
    final previous = state.operation;
    if (id == null || previous == null) {
      emit(state.copyWith(failure: _missingRestaurant));
      return;
    }

    emit(
      state.copyWith(
        operation: previous.copyWith(minOrderXof: event.valueXof),
        pendingMinOrderXof: true,
        clearFailure: true,
      ),
    );

    final result = await repository.setMinOrderXof(id, event.valueXof);
    if (isClosed) return;

    switch (result) {
      case Success<RestaurantOperation, Failure>(:final value):
        emit(state.copyWith(operation: value, pendingMinOrderXof: false));
      case FailureResult<RestaurantOperation, Failure>(:final failure):
        emit(
          state.copyWith(
            operation: previous,
            pendingMinOrderXof: false,
            failure: failure,
          ),
        );
    }
  }

  Set<String> _withoutPending(String orderId) => {
    for (final id in state.pendingOrderIds)
      if (id != orderId) id,
  };
}
