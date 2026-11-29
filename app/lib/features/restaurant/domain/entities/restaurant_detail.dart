import 'package:equatable/equatable.dart';

import '../../../catalog/domain/entities/catalog_entities.dart';

/// Fiche restaurant complète : le menu est embarqué dans `GET /restaurants/:id`.
/// Dart pur — aucune dépendance Flutter/Dio.
class RestaurantDetail extends Equatable {
  const RestaurantDetail({
    required this.restaurant,
    required this.categories,
    required this.items,
  });

  final Restaurant restaurant;
  final List<MenuCategory> categories;
  final List<MenuItem> items;

  @override
  List<Object?> get props => [restaurant, categories, items];
}

/// Fiche plat : l'item et son restaurant (le menu est embarqué dans la fiche
/// restaurant). Évite une seconde requête pour le hero et le bandeau prep.
class ItemDetail extends Equatable {
  const ItemDetail({required this.item, required this.restaurant});

  final MenuItem item;
  final Restaurant restaurant;

  @override
  List<Object?> get props => [item, restaurant];
}
