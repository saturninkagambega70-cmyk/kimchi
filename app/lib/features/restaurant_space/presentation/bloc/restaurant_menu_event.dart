import 'package:equatable/equatable.dart';

import '../../domain/entities/restaurant_menu.dart';

sealed class RestaurantMenuEvent extends Equatable {
  const RestaurantMenuEvent();

  @override
  List<Object?> get props => [];
}

/// Chargement initial ; `restaurantId` vient du JWT du compte connecté.
final class RestaurantMenuStarted extends RestaurantMenuEvent {
  const RestaurantMenuStarted(this.restaurantId);

  final String restaurantId;

  @override
  List<Object?> get props => [restaurantId];
}

final class RestaurantMenuRefreshed extends RestaurantMenuEvent {
  const RestaurantMenuRefreshed();
}

final class MenuCategoryCreated extends RestaurantMenuEvent {
  const MenuCategoryCreated(this.name);

  final String name;

  @override
  List<Object?> get props => [name];
}

final class MenuItemCreated extends RestaurantMenuEvent {
  const MenuItemCreated(this.input);

  final MenuItemInput input;

  @override
  List<Object?> get props => [input];
}

/// Patch partiel envoyé à `PATCH /menu/items/:itemId` (disponibilité, prix…).
final class MenuItemUpdated extends RestaurantMenuEvent {
  const MenuItemUpdated(this.itemId, this.patch);

  final String itemId;
  final Map<String, dynamic> patch;

  @override
  List<Object?> get props => [itemId, patch];
}

final class MenuItemDeleted extends RestaurantMenuEvent {
  const MenuItemDeleted(this.itemId);

  final String itemId;

  @override
  List<Object?> get props => [itemId];
}
