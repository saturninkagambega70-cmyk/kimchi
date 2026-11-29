import '../../../core/network/api_client.dart';
import '../domain/entities/catalog_entities.dart';
import 'models/catalog_models.dart';

/// Accès HTTP brut au catalogue. Les erreurs Dio sont déjà converties en
/// `Failure` par `ApiClient` ; ce fichier ne connaît que les réponses JSON.
class CatalogRemoteDataSource {
  const CatalogRemoteDataSource(this._api);

  final ApiClient _api;

  Future<List<Zone>> zones() async {
    final json = await _api.getJson('/zones');
    return zonesFromJson(json);
  }

  Future<RestaurantPage> restaurants({
    String? zoneId,
    String? query,
    int page = 1,
    int limit = 20,
  }) async {
    final params = <String, String>{
      'page': '$page',
      'limit': '$limit',
      if (zoneId != null && zoneId.isNotEmpty) 'zoneId': zoneId,
      if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
    };
    final uri = Uri(queryParameters: params);
    final json = await _api.getJson('/restaurants${uri.toString()}');
    return restaurantPageFromJson(json);
  }

  /// L'API ne filtre pas les items par themselves : on récupère le menu du
  /// restaurant (déjà paginé en amont) et on filtre côté domaine.
  Future<List<MenuItem>> menuOf(String restaurantId) async {
    final json = await _api.getJson('/restaurants/$restaurantId');
    final data = asMap(json['data']) ?? const <String, dynamic>{};
    final menu = asMap(data['menu']) ?? const <String, dynamic>{};
    return menuItemsFromJson({'data': menu['items'] ?? const []});
  }
}
