import 'package:equatable/equatable.dart';

import '../../../orders/domain/entities/order.dart';

sealed class RestaurantSpaceEvent extends Equatable {
  const RestaurantSpaceEvent();

  @override
  List<Object?> get props => [];
}

/// Chargement initial. `restaurantId` surcharge celui fourni au bloc (utile
/// pour un admin qui ouvre le restaurant d'un autre compte).
final class RestaurantSpaceStarted extends RestaurantSpaceEvent {
  const RestaurantSpaceStarted({this.restaurantId});

  final String? restaurantId;

  @override
  List<Object?> get props => [restaurantId];
}

final class RestaurantSpaceRefreshed extends RestaurantSpaceEvent {
  const RestaurantSpaceRefreshed();
}

/// Transition réelle vers un statut de la machine à états de l'API.
final class OrderStatusChanged extends RestaurantSpaceEvent {
  const OrderStatusChanged(this.orderId, this.status);

  final String orderId;
  final OrderStatus status;

  @override
  List<Object?> get props => [orderId, status];
}

final class AcceptingOrdersChanged extends RestaurantSpaceEvent {
  const AcceptingOrdersChanged(this.value);

  final bool value;

  @override
  List<Object?> get props => [value];
}

final class MinOrderChanged extends RestaurantSpaceEvent {
  const MinOrderChanged(this.valueXof);

  final int valueXof;

  @override
  List<Object?> get props => [valueXof];
}
