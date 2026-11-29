import 'package:equatable/equatable.dart';

sealed class AdminEvent extends Equatable {
  const AdminEvent();

  @override
  List<Object?> get props => [];
}

final class AdminStarted extends AdminEvent {
  const AdminStarted();
}

final class AdminRefreshed extends AdminEvent {
  const AdminRefreshed();
}

/// PATCH `/admin/restaurants/:id` — seuls les champs fournis sont envoyés.
final class AdminRestaurantPatched extends AdminEvent {
  const AdminRestaurantPatched(
    this.id, {
    this.acceptingOrders,
    this.minOrderXof,
  });

  final String id;
  final bool? acceptingOrders;
  final int? minOrderXof;

  @override
  List<Object?> get props => [id, acceptingOrders, minOrderXof];
}
