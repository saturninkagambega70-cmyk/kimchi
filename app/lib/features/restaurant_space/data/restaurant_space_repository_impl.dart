import '../../../core/error/errors.dart';
import '../../../features/orders/domain/entities/order.dart';
import '../domain/entities/restaurant_operation.dart';
import '../domain/repositories/restaurant_space_repository.dart';
import 'restaurant_space_remote_data_source.dart';

/// Unique traduction `Failure` → `Result` de l'espace restaurant.
class RestaurantSpaceRepositoryImpl implements RestaurantSpaceRepository {
  const RestaurantSpaceRepositoryImpl(this._remote);

  final RestaurantSpaceRemoteDataSource _remote;

  static const _malformed = ServerFailure(
    'Réponse API invalide',
    statusCode: 200,
    code: 'malformed_response',
  );

  @override
  Future<Result<OrderPage, Failure>> orders({
    String? restaurantId,
    int page = 1,
    int limit = 20,
  }) => _run(
    () => _remote.orders(restaurantId: restaurantId, page: page, limit: limit),
  );

  @override
  Future<Result<Order, Failure>> transitionStatus(
    String orderId,
    OrderStatus status,
  ) => _run(() => _remote.transitionStatus(orderId, status));

  @override
  Future<Result<RestaurantOperation, Failure>> operation(String restaurantId) =>
      _run(() => _remote.operation(restaurantId));

  @override
  Future<Result<RestaurantOperation, Failure>> setAcceptingOrders(
    String restaurantId,
    bool value,
  ) => _run(
    () => _remote.patchRestaurant(restaurantId, {'acceptingOrders': value}),
  );

  @override
  Future<Result<RestaurantOperation, Failure>> setMinOrderXof(
    String restaurantId,
    int valueXof,
  ) => _run(
    () => _remote.patchRestaurant(restaurantId, {'minOrderXof': valueXof}),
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
