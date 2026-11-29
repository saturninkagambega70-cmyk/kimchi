import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/entities/catalog_entities.dart';
import 'models/catalog_models.dart';

/// Cache local de `/restaurants` (F9). Abstrait pour pouvoir être mocké dans
/// les bloc_tests sans plugin natif.
abstract class CatalogCache {
  Future<RestaurantPage?> read({
    String? zoneId,
    String? query,
    int page = 1,
    int limit = 20,
  });

  Future<void> write({required String key, required RestaurantPage page});

  String keyOf({String? zoneId, String? query, int page = 1, int limit = 20});
}

class SharedPreferencesCatalogCache implements CatalogCache {
  SharedPreferencesCatalogCache(this._preferences);

  final SharedPreferences _preferences;

  static const _prefix = 'kimchi_catalog_restaurants_v1:';

  @override
  String keyOf({String? zoneId, String? query, int page = 1, int limit = 20}) =>
      '$_prefix${zoneId ?? '*'}:${(query ?? '').trim()}:$page:$limit';

  @override
  Future<RestaurantPage?> read({
    String? zoneId,
    String? query,
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final raw = _preferences.getString(
        keyOf(zoneId: zoneId, query: query, page: page, limit: limit),
      );
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      final map = asMap(decoded);
      if (map == null) return null;
      return restaurantPageFromJson(map);
    } on Object {
      // JSON corrompu ou préférence indisponible : cache manquant, pas une
      // erreur affichée à l'utilisateur.
      return null;
    }
  }

  @override
  Future<void> write({
    required String key,
    required RestaurantPage page,
  }) async {
    try {
      await _preferences.setString(key, jsonEncode(restaurantPageToJson(page)));
    } on Object {
      // Le réseau reste la source de vérité : un échec d'écriture est muet.
    }
  }
}

/// Cache en mémoire utilisé par les tests (aucun plugin native).
class InMemoryCatalogCache implements CatalogCache {
  final Map<String, RestaurantPage> _pages = <String, RestaurantPage>{};

  @override
  String keyOf({String? zoneId, String? query, int page = 1, int limit = 20}) =>
      '$zoneId:${(query ?? '').trim()}:$page:$limit';

  @override
  Future<RestaurantPage?> read({
    String? zoneId,
    String? query,
    int page = 1,
    int limit = 20,
  }) async =>
      _pages[keyOf(zoneId: zoneId, query: query, page: page, limit: limit)];

  @override
  Future<void> write({
    required String key,
    required RestaurantPage page,
  }) async {
    _pages[key] = page;
  }
}
