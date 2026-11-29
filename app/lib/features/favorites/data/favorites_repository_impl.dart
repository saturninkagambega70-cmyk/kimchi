import '../../../core/error/errors.dart';
import '../../../core/network/token_storage.dart';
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
  Future<Result<Favorite, Failure>> add(FavoriteTarget target) => _run(
    () async => (await _isGuest) ? _local.add(target) : _remote.add(target),
  );

  @override
  Future<Result<void, Failure>> remove(FavoriteTarget target) => _run(() async {
    if (await _isGuest) {
      await _local.remove(target);
      return;
    }
    await _remote.remove(target);
  });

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
