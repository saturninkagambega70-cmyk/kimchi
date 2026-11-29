import '../../../core/models/models.dart';
import '../domain/entities/catalog_entities.dart';

/// Frontière presentation : entités API → modèles UI Kimchi existants.
/// Le domaine reste pur ; aucun widget ni Dio n'est importé côté domaine.

const _defaultZoneLat = 12.3651;
const _defaultZoneLng = -1.5419;
const _defaultZoneRadiusKm = 5.0;

String _assetPhoto(String? value) {
  if (value == null || value.isEmpty) return '';
  return value.startsWith('assets/') ? value : '';
}

String _dishPhoto(String name) {
  final lower = name.toLowerCase();
  if (lower.contains('riz')) return 'assets/photos/riz-gras.jpg';
  if (lower.contains('tô') || lower.contains('gombo')) {
    return 'assets/photos/to-gombo.jpg';
  }
  if (lower.contains('gingembre') || lower.contains('bissap')) {
    return 'assets/photos/bissap.jpg';
  }
  if (lower.contains('brochette') || lower.contains('grillé')) {
    return 'assets/photos/brochettes.jpg';
  }
  if (lower.contains('poisson')) return 'assets/photos/brochettes.jpg';
  if (lower.contains('poulet')) return 'assets/photos/brochettes.jpg';
  return 'assets/photos/riz-gras.jpg';
}

RestaurantModel restaurantToUi(Restaurant restaurant, {Zone? zone}) {
  final photos = restaurant.photos
      .map(_assetPhoto)
      .where((p) => p.isNotEmpty)
      .toList();
  return RestaurantModel(
    id: restaurant.id,
    name: restaurant.name,
    zoneId: restaurant.zoneId,
    zoneCenterLat: zone?.centerLat ?? _defaultZoneLat,
    zoneCenterLng: zone?.centerLng ?? _defaultZoneLng,
    zoneRadiusKm: zone?.radiusKm ?? _defaultZoneRadiusKm,
    minOrderXof: restaurant.minOrderXof,
    prepTimeMin: restaurant.prepTimeMin,
    photos: photos.isEmpty ? <String>['assets/photos/chez-awa.jpg'] : photos,
    openHourMinutes: restaurant.openHourMinutes,
    closeHourMinutes: restaurant.closeHourMinutes,
    // Le seed n'expose pas ces capacités : elles restent celles du prototype.
    pickupEnabled: true,
    fullCodEnabled: true,
    phoneE164: restaurant.phone,
  );
}

List<RestaurantModel> restaurantsToUi(
  Iterable<Restaurant> restaurants, {
  Iterable<Zone> zones = const <Zone>[],
}) {
  final byId = <String, Zone>{for (final zone in zones) zone.id: zone};
  return restaurants
      .map((r) => restaurantToUi(r, zone: byId[r.zoneId]))
      .toList(growable: false);
}

MenuCategoryModel categoryToUi(MenuCategory category) => MenuCategoryModel(
  id: category.id,
  restaurantId: category.restaurantId,
  name: category.name,
);

MenuItemModel itemToUi(MenuItem item) => MenuItemModel(
  id: item.id,
  restaurantId: item.restaurantId,
  categoryId: item.categoryId,
  name: item.name,
  description: item.description,
  priceXof: item.priceXof,
  available: item.available,
  photoAsset: _assetPhoto(item.photo).isEmpty
      ? _dishPhoto(item.name)
      : _assetPhoto(item.photo),
  ingredients: item.ingredients.isEmpty ? null : item.ingredients,
);
