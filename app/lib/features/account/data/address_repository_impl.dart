import '../../../core/error/errors.dart';
import '../../../core/network/token_storage.dart';
import '../domain/entities/address.dart';
import '../domain/repositories/address_repository.dart';
import 'address_local_storage.dart';
import 'address_remote_data_source.dart';

/// Une repository, deux backends : `/addresses` authentifié quand un access
/// token est présent, stockage local (SharedPreferences) pour l'invité.
///
/// `update` : l'API n'a pas encore `PATCH /addresses/:id`. On fait donc
/// `DELETE` puis `POST` — côté serveur l'id Mongo est régénéré (impossible à
/// conserver), côté invité l'id local est lui bien préservé. En cas d'échec du
/// `POST`, l'erreur est renvoyée et le bloc recharge la liste serveur pour ne
/// jamais afficher d'adresse fantôme.
class AddressRepositoryImpl implements AddressRepository {
  const AddressRepositoryImpl(this._remote, this._local, this._tokens);

  /// Forme nommée pour le composition root (`injection.dart`).
  AddressRepositoryImpl.named({
    required AddressRemoteDataSource remote,
    required AddressLocalStorage local,
    required TokenStorage tokens,
  }) : this(remote, local, tokens);

  final AddressRemoteDataSource _remote;
  final AddressLocalStorage _local;
  final TokenStorage _tokens;

  static const _malformed = ServerFailure(
    'Réponse API invalide',
    statusCode: 200,
    code: 'malformed_response',
  );
  static const _notFound = ServerFailure(
    'Adresse introuvable',
    statusCode: 404,
    code: 'not_found',
  );
  static const _cache = CacheFailure();

  @override
  Future<Result<List<Address>, Failure>> list() =>
      _run(() async => await _isRemote() ? _remote.list() : _local.readAll());

  @override
  Future<Result<Address, Failure>> create(AddressInput input) => _run(() async {
    if (await _isRemote()) return _remote.create(input);
    final all = await _local.readAll();
    final created = Address(
      id: 'local-${DateTime.now().microsecondsSinceEpoch}',
      label: input.label.trim(),
      line: input.line.trim(),
      zoneId: input.zoneId,
      lat: input.lat,
      lng: input.lng,
    );
    await _local.saveAll([...all, created]);
    return created;
  });

  @override
  Future<Result<Address, Failure>> update(Address address) => _run(() async {
    if (!await _isRemote()) {
      final all = await _local.readAll();
      final index = all.indexWhere((item) => item.id == address.id);
      if (index < 0) throw _notFound;
      final updated = [
        ...all.sublist(0, index),
        address,
        ...all.skip(index + 1),
      ];
      await _local.saveAll(updated);
      return address;
    }
    // Pas de PATCH côté API : suppression puis création. Le nouvel id est
    // celui renvoyé par le serveur ; l'UI se rafraîchit à partir de la réponse.
    await _remote.remove(address.id ?? '');
    return _remote.create(
      AddressInput(
        label: address.label,
        line: address.line,
        zoneId: address.zoneId,
        lat: address.lat,
        lng: address.lng,
      ),
    );
  });

  @override
  Future<Result<void, Failure>> remove(String id) => _run<Null>(() async {
    if (await _isRemote()) {
      await _remote.remove(id);
      return null;
    }
    final remaining = (await _local.readAll())
        .where((item) => item.id != id)
        .toList(growable: false);
    await _local.saveAll(remaining);
    return null;
  });

  Future<bool> _isRemote() async {
    final token = await _tokens.readAccessToken();
    return token != null && token.trim().isNotEmpty;
  }

  Future<Result<T, Failure>> _run<T>(Future<T> Function() call) async {
    try {
      return Success<T, Failure>(await call());
    } on Failure catch (failure) {
      return FailureResult<T, Failure>(failure);
    } on FormatException catch (_) {
      return FailureResult<T, Failure>(_malformed);
    } on Object catch (_) {
      // SharedPreferences indisponible ou erreur inattendue : jamais une
      // exception ne doit traverser la frontière data/ → presentation/.
      return FailureResult<T, Failure>(_cache);
    }
  }
}
