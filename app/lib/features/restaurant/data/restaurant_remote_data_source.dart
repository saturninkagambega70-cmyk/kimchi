import '../../catalog/data/models/catalog_models.dart';
import '../../catalog/domain/entities/catalog_entities.dart';
import '../../../core/network/api_client.dart';
import '../domain/entities/restaurant_detail.dart';

class RestaurantRemoteDataSource {
  const RestaurantRemoteDataSource(this._api);

  final ApiClient _api;

  Future<RestaurantDetail> detail(String restaurantId) async {
    final json = await _api.getJson('/restaurants/$restaurantId');
    final data =
        asMap(json['data']) ??
        (throw const FormatException(
          'Réponse API invalide : restaurant manquant',
        ));
    final menu = asMap(data['menu']) ?? const <String, dynamic>{};
    final restaurants = restaurantPageFromJson({
      'data': [data],
      'meta': {'page': 1, 'limit': 1, 'total': 1},
    });
    final restaurant =
        restaurants.items.firstOrNull ??
        (throw const FormatException(
          'Réponse API invalide : restaurant illisible',
        ));
    final categories = <MenuCategory>[];
    for (final entry in _items(menu['categories'])) {
      categories.add(MenuCategoryModelDto.fromJson(entry).toEntity());
    }
    final items = <MenuItem>[];
    for (final entry in _items(menu['items'])) {
      items.add(MenuItemModelDto.fromJson(entry).toEntity());
    }
    return RestaurantDetail(
      restaurant: restaurant,
      categories: categories,
      items: items,
    );
  }

  /// Retourne le `restaurantId` propriétaire d'un item sans route dédiée :
  /// on parcourt la première page du catalogue puis les menus.
  Future<String?> restaurantIdOfItem(String itemId) async {
    final page = restaurantPageFromJson(
      await _api.getJson('/restaurants?page=1&limit=50'),
    );
    for (final restaurant in page.items) {
      final itemDetail = await detail(restaurant.id);
      if (itemDetail.items.any((item) => item.id == itemId)) {
        return restaurant.id;
      }
    }
    return null;
  }

  List<Map<String, dynamic>> _items(Object? value) {
    final result = <Map<String, dynamic>>[];
    if (value is! List) return result;
    for (final entry in value) {
      final map = asMap(entry);
      if (map != null) result.add(map);
    }
    return result;
  }
}
