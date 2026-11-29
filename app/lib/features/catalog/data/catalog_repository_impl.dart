import '../../../core/error/errors.dart';
import '../domain/entities/catalog_entities.dart';
import '../domain/repositories/catalog_repository.dart';
import 'catalog_cache.dart';
import 'catalog_remote_data_source.dart';

/// Frontière `data/` : JSON → entités, `Failure` → `Result`, écriture du cache.
/// Ni le domaine ni la présentation ne voient Dio ni `SharedPreferences`.
class CatalogRepositoryImpl implements CatalogRepository {
  const CatalogRepositoryImpl(this._remote, this._cache);

  final CatalogRemoteDataSource _remote;
  final CatalogCache _cache;

  static const _malformed = ServerFailure(
    'Réponse API invalide',
    statusCode: 200,
    code: 'malformed_response',
  );

  @override
  Future<Result<List<Zone>, Failure>> zones() async {
    try {
      return Success<List<Zone>, Failure>(await _remote.zones());
    } on Failure catch (failure) {
      return FailureResult<List<Zone>, Failure>(failure);
    } on FormatException catch (_) {
      return const FailureResult<List<Zone>, Failure>(_malformed);
    }
  }

  @override
  Future<RestaurantPage?> cachedRestaurants({
    String? zoneId,
    String? query,
    int page = 1,
    int limit = 20,
  }) => _cache.read(zoneId: zoneId, query: query, page: page, limit: limit);

  @override
  Future<Result<RestaurantPage, Failure>> restaurants({
    String? zoneId,
    String? query,
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final result = await _remote.restaurants(
        zoneId: zoneId,
        query: query,
        page: page,
        limit: limit,
      );
      try {
        await _cache.write(
          key: _cache.keyOf(
            zoneId: zoneId,
            query: query,
            page: page,
            limit: limit,
          ),
          page: result,
        );
      } on Object {
        // Cache best-effort : une erreur d'écriture ne doit pas cacher
        // une réponse réseau valide.
      }
      return Success<RestaurantPage, Failure>(result);
    } on Failure catch (failure) {
      return FailureResult<RestaurantPage, Failure>(failure);
    } on FormatException catch (_) {
      return const FailureResult<RestaurantPage, Failure>(_malformed);
    }
  }

  @override
  Future<Result<List<MenuItem>, Failure>> menuItems(
    List<String> restaurantIds,
  ) async {
    final items = <MenuItem>[];
    for (final id in restaurantIds) {
      try {
        items.addAll(await _remote.menuOf(id));
      } on Failure catch (_) {
        // Un menu indisponible ne doit pas vider les autres : la page
        // restaurants reste affichable (F7 — dégradation gracieuse).
        continue;
      } on FormatException catch (_) {
        continue;
      }
    }
    return Success<List<MenuItem>, Failure>(items);
  }
}
