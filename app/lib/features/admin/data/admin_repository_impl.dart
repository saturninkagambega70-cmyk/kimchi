import '../../../core/error/errors.dart';
import '../../restaurant_space/domain/entities/restaurant_operation.dart';
import '../domain/entities/admin_overview.dart';
import '../domain/repositories/admin_repository.dart';
import 'admin_remote_data_source.dart';

/// Unique traduction `Failure` → `Result` de l'espace admin.
class AdminRepositoryImpl implements AdminRepository {
  const AdminRepositoryImpl(this._remote);

  final AdminRemoteDataSource _remote;

  static const _malformed = ServerFailure(
    'Réponse API invalide',
    statusCode: 200,
    code: 'malformed_response',
  );

  @override
  Future<Result<AdminOverview, Failure>> overview() => _run(_remote.overview);

  @override
  Future<Result<RestaurantOperation, Failure>> patchRestaurant(
    String id, {
    bool? acceptingOrders,
    String? name,
    int? minOrderXof,
  }) => _run(
    () => _remote.patchRestaurant(
      id,
      acceptingOrders: acceptingOrders,
      name: name,
      minOrderXof: minOrderXof,
    ),
  );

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
