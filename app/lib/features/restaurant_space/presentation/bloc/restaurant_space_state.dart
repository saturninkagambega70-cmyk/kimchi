import 'package:equatable/equatable.dart';

import '../../../../core/error/errors.dart';
import '../../../orders/domain/entities/order.dart';
import '../../domain/entities/restaurant_operation.dart';

enum RestaurantSpaceStatus { initial, loading, content, failure }

final class RestaurantSpaceState extends Equatable {
  const RestaurantSpaceState({
    this.status = RestaurantSpaceStatus.initial,
    this.orders = const <Order>[],
    this.operation,
    this.failure,
    this.pendingOrderIds = const <String>{},
    this.pendingAcceptingOrders = false,
    this.pendingMinOrderXof = false,
  });

  final RestaurantSpaceStatus status;
  final List<Order> orders;
  final RestaurantOperation? operation;
  final Failure? failure;
  final Set<String> pendingOrderIds;
  final bool pendingAcceptingOrders;
  final bool pendingMinOrderXof;

  int get totalCount => orders.length;
  int get placedCount => _count(OrderStatus.placed);
  int get acceptedCount => _count(OrderStatus.accepted);
  int get preparingCount => _count(OrderStatus.preparing);
  int get readyCount => _count(OrderStatus.ready);

  /// Commandes encore en attente d'une décision du restaurant.
  int get pendingDecisionCount => placedCount;

  /// Commandes non terminales (hors livrées / annulées).
  int get activeCount =>
      orders.where((order) => !order.status.isTerminal).length;

  bool get isEmpty => status == RestaurantSpaceStatus.content && orders.isEmpty;

  bool isOrderPending(String orderId) => pendingOrderIds.contains(orderId);

  int _count(OrderStatus status) =>
      orders.where((order) => order.status == status).length;

  RestaurantSpaceState copyWith({
    RestaurantSpaceStatus? status,
    List<Order>? orders,
    RestaurantOperation? operation,
    Failure? failure,
    Set<String>? pendingOrderIds,
    bool? pendingAcceptingOrders,
    bool? pendingMinOrderXof,
    bool clearFailure = false,
    bool clearOperation = false,
  }) => RestaurantSpaceState(
    status: status ?? this.status,
    orders: orders ?? this.orders,
    operation: clearOperation ? null : operation ?? this.operation,
    failure: clearFailure ? null : failure ?? this.failure,
    pendingOrderIds: pendingOrderIds ?? this.pendingOrderIds,
    pendingAcceptingOrders:
        pendingAcceptingOrders ?? this.pendingAcceptingOrders,
    pendingMinOrderXof: pendingMinOrderXof ?? this.pendingMinOrderXof,
  );

  @override
  List<Object?> get props => [
    status,
    orders,
    operation,
    failure,
    pendingOrderIds,
    pendingAcceptingOrders,
    pendingMinOrderXof,
  ];
}
