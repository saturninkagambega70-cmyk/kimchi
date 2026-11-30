import '../../../core/error/errors.dart';
import '../domain/entities/partner_request.dart';
import '../domain/repositories/partner_repository.dart';
import 'partner_remote_data_source.dart';

/// Unique traduction `Failure` → `Result` de la feature partenaire.
class PartnerRepositoryImpl implements PartnerRepository {
  const PartnerRepositoryImpl(this._remote);

  final PartnerRemoteDataSource _remote;

  static const _malformed = ServerFailure(
    'Réponse API invalide',
    statusCode: 200,
    code: 'malformed_response',
  );

  @override
  Future<Result<PartnerRequest, Failure>> submit(PartnerRequestInput input) =>
      _run(() => _remote.submit(input));

  @override
  Future<Result<PartnerRequest?, Failure>> mine() => _run(_remote.mine);

  Future<Result<T, Failure>> _run<T>(Future<T> Function() call) async {
    try {
      return Success<T, Failure>(await call());
    } on Failure catch (failure) {
      return FailureResult<T, Failure>(failure);
    } on FormatException catch (_) {
      return FailureResult<T, Failure>(_malformed);
    }
  }
}
