import 'package:equatable/equatable.dart';

/// Entités du catalogue — Dart pur : ni Flutter, ni Dio, ni JSON.
/// Les DTO JSON vivent dans `data/models/` et sont convertis à la frontière.

class Zone extends Equatable {
  const Zone({
    required this.id,
    required this.name,
    required this.centerLat,
    required this.centerLng,
    required this.radiusKm,
  });

  final String id;
  final String name;
  final double centerLat;
  final double centerLng;
  final double radiusKm;

  @override
  List<Object?> get props => [id, name, centerLat, centerLng, radiusKm];
}

class Restaurant extends Equatable {
  const Restaurant({
    required this.id,
    required this.name,
    required this.zoneId,
    required this.address,
    required this.phone,
    required this.photos,
    required this.openHourMinutes,
    required this.closeHourMinutes,
    required this.minOrderXof,
    required this.prepTimeMin,
    required this.deliveryFeeXof,
    required this.acceptingOrders,
    required this.openNow,
    this.ratingAvg = 0,
    this.ratingCount = 0,
  });

  final String id;
  final String name;
  final String zoneId;
  final String address;
  final String? phone;
  final List<String> photos;
  final int openHourMinutes;
  final int closeHourMinutes;

  /// Montants entiers en XOF (jamais de double, BR-06).
  final int minOrderXof;
  final int deliveryFeeXof;
  final int prepTimeMin;
  final bool acceptingOrders;

  /// Valeur calculée par l'API (`isOpenNow`) — aucun statut inventé côté app.
  final bool openNow;
  final double ratingAvg;
  final int ratingCount;

  @override
  List<Object?> get props => [
    id,
    name,
    zoneId,
    address,
    phone,
    photos,
    openHourMinutes,
    closeHourMinutes,
    minOrderXof,
    deliveryFeeXof,
    prepTimeMin,
    acceptingOrders,
    openNow,
    ratingAvg,
    ratingCount,
  ];
}

class MenuCategory extends Equatable {
  const MenuCategory({
    required this.id,
    required this.restaurantId,
    required this.name,
    required this.sortOrder,
  });

  final String id;
  final String restaurantId;
  final String name;
  final int sortOrder;

  @override
  List<Object?> get props => [id, restaurantId, name, sortOrder];
}

class MenuItem extends Equatable {
  const MenuItem({
    required this.id,
    required this.restaurantId,
    required this.categoryId,
    required this.name,
    required this.description,
    required this.priceXof,
    required this.available,
    required this.photo,
    required this.ingredients,
  });

  final String id;
  final String restaurantId;
  final String categoryId;
  final String name;
  final String description;
  final int priceXof;
  final bool available;
  final String? photo;
  final List<String> ingredients;

  @override
  List<Object?> get props => [
    id,
    restaurantId,
    categoryId,
    name,
    description,
    priceXof,
    available,
    photo,
    ingredients,
  ];
}

/// Page de `/restaurants` avec la `meta` de pagination de l'API.
class RestaurantPage extends Equatable {
  const RestaurantPage({
    required this.items,
    required this.page,
    required this.limit,
    required this.total,
  });

  final List<Restaurant> items;
  final int page;
  final int limit;
  final int total;

  bool get hasMore => page * limit < total;

  @override
  List<Object?> get props => [items, page, limit, total];
}
