import '../../../core/error/errors.dart';
import '../../../core/network/token_storage.dart';
import '../../../core/utils/ids.dart';
import '../domain/entities/favorite.dart';
import '../domain/repositories/favorites_repository.dart';
import 'favorites_local_storage.dart';
import 'favorites_remote_data_source.dart';

/// Frontière `data/` : invité → stockage local, connecté → API, et toujours
/// un `Result` (aucune exception ne franchit cette couche).
class FavoritesRepositoryImpl implements FavoritesRepository {
  const FavoritesRepositoryImpl(this._remote, this._local, this._tokenStorage);

  final FavoritesRemoteDataSource _remote;
  final FavoritesLocalStorage _local;
  final TokenStorage _tokenStorage;

  static const _malformed = ServerFailure(
    'Réponse API invalide',
    statusCode: 200,
    code: 'malformed_response',
  );
  static const _unexpected = ServerFailure(
    'Erreur inattendue',
    statusCode: 0,
    code: 'unexpected',
  );

  @override
  Future<Result<List<Favorite>, Failure>> load() =>
      _run(() async => (await _isGuest) ? _local.load() : _remote.load());

  @override
  Future<Result<Favorite, Failure>> add(FavoriteTarget target) =>
      _run(() async {
        if (await _isGuest) return _local.add(target);
        _checkRemoteId(target);
        return _remote.add(target);
      });

  @override
  Future<Result<void, Failure>> remove(FavoriteTarget target) => _run(() async {
    if (await _isGuest) {
      await _local.remove(target);
      return;
    }
    _checkRemoteId(target);
    await _remote.remove(target);
  });

  /// Un id du catalogue de démonstration n'est pas un ObjectId : le refuser
  /// avant l'envoi évite une 422 Zod sans message lisible pour l'utilisateur.
  void _checkRemoteId(FavoriteTarget target) {
    final id = target.restaurantId ?? target.menuItemId ?? '';
    if (isApiObjectId(id)) return;
    throw ServerFailure(
      'ObjectId invalide',
      statusCode: 422,
      code: 'validation',
      fieldErrors: [
        FieldError(
          target.restaurantId != null ? 'restaurantId' : 'menuItemId',
          'invalid_object_id',
        ),
      ],
    );
  }

  Future<bool> get _isGuest async {
    final token = await _tokenStorage.readAccessToken();
    return token == null || token.trim().isEmpty;
  }

  Future<Result<T, Failure>> _run<T>(Future<T> Function() call) async {
    try {
      return Success<T, Failure>(await call());
    } on Failure catch (failure) {
      return FailureResult<T, Failure>(failure);
    } on FormatException catch (_) {
      return FailureResult<T, Failure>(_malformed);
    } on Object catch (_) {
      return FailureResult<T, Failure>(_unexpected);
    }
  }
}
