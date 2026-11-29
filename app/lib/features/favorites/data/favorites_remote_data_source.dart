import '../../../core/network/api_client.dart';
import '../domain/entities/favorite.dart';

/// Accès HTTP aux routes `/favorites`. Dio reste confiné dans [ApiClient] :
/// cette classe ne manipule que des `Map<String, dynamic>` et lève des
/// `Failure` (jamais de `DioException`).
class FavoritesRemoteDataSource {
  const FavoritesRemoteDataSource(this._api);

  final ApiClient _api;

  Future<List<Favorite>> load() async {
    final json = await _api.getJson('/favorites', authenticated: true);
    final data = json['data'];
    if (data is! List) {
      throw const FormatException('Réponse API invalide : favoris manquants');
    }
    return data.map(_favoriteFromJson).toList();
  }

  Future<Favorite> add(FavoriteTarget target) async {
    final json = await _api.postJson(
      '/favorites',
      data: target.restaurantId != null
          ? <String, dynamic>{'restaurantId': target.restaurantId}
          : <String, dynamic>{'menuItemId': target.menuItemId},
      authenticated: true,
    );
    return _one(json);
  }

  Future<void> remove(FavoriteTarget target) async {
    final path = target.restaurantId != null
        ? '/favorites/restaurant/${target.restaurantId}'
        : '/favorites/item/${target.menuItemId}';
    await _api.deleteVoid(path, authenticated: true);
  }

  Favorite _one(Map<String, dynamic> json) {
    final data = json['data'];
    if (data is! Map) {
      throw const FormatException('Réponse API invalide : favori manquant');
    }
    return _favoriteFromJson(
      data is Map<String, dynamic>
          ? data
          : data.map((key, value) => MapEntry<String, dynamic>('$key', value)),
    );
  }

  Favorite _favoriteFromJson(Object? raw) {
    if (raw is! Map) {
      throw const FormatException('Réponse API invalide : favori manquant');
    }
    final map = raw is Map<String, dynamic>
        ? raw
        : raw.map((key, value) => MapEntry<String, dynamic>('$key', value));
    final restaurantId = map['restaurantId']?.toString();
    final menuItemId = map['menuItemId']?.toString();
    if (restaurantId != null && restaurantId.isNotEmpty) {
      return Favorite(
        target: FavoriteTarget.restaurant(restaurantId),
        id: map['_id']?.toString() ?? map['id']?.toString(),
      );
    }
    if (menuItemId != null && menuItemId.isNotEmpty) {
      return Favorite(
        target: FavoriteTarget.dish(menuItemId),
        id: map['_id']?.toString() ?? map['id']?.toString(),
      );
    }
    throw const FormatException(
      'Réponse API invalide : cible du favori absente',
    );
  }
}
