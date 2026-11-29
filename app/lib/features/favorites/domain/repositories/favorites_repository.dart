import '../../../../core/error/errors.dart';
import '../entities/favorite.dart';

/// Frontière domain : aucune implémentation Dio/SharedPreferences ici.
abstract interface class FavoritesRepository {
  Future<Result<List<Favorite>, Failure>> load();

  Future<Result<Favorite, Failure>> add(FavoriteTarget target);

  Future<Result<void, Failure>> remove(FavoriteTarget target);
}
