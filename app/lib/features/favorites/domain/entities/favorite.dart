import 'package:equatable/equatable.dart';

/// Cible d'un favori : restaurant OU plat, jamais les deux.
///
/// [key] est l'identité stable utilisée par le stockage local des invités et
/// par le bloc pour suivre les toggles en attente (pending).
final class FavoriteTarget extends Equatable {
  const FavoriteTarget._(this.restaurantId, this.menuItemId);

  const factory FavoriteTarget.restaurant(String id) = _RestaurantTarget;

  const factory FavoriteTarget.dish(String id) = _DishTarget;

  final String? restaurantId;
  final String? menuItemId;

  String get key => restaurantId != null ? 'r:$restaurantId' : 'd:$menuItemId';

  @override
  List<Object?> get props => [key];
}

final class _RestaurantTarget extends FavoriteTarget {
  const _RestaurantTarget(String id) : super._(id, null);
}

final class _DishTarget extends FavoriteTarget {
  const _DishTarget(String id) : super._(null, id);
}

/// Favori tel que renvoyé par l'API (ou reconstruit depuis le local).
/// [id] est l'identifiant Mongo pour un compte, la clé cible pour un invité.
final class Favorite extends Equatable {
  const Favorite({required this.target, this.id});

  final FavoriteTarget target;
  final String? id;

  @override
  List<Object?> get props => [target, id];
}
