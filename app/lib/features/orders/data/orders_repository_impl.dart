import '../../../core/error/errors.dart';
import '../domain/entities/order.dart';
import '../domain/repositories/orders_repository.dart';
import 'orders_remote_data_source.dart';

class OrdersRepositoryImpl implements OrdersRepository {
  const OrdersRepositoryImpl(this._remote);

  final OrdersRemoteDataSource _remote;

  static const _malformed = ServerFailure(
    'Réponse API invalide',
    statusCode: 200,
    code: 'malformed_response',
  );
  static const _notDelivered = ServerFailure(
    'Seule une commande livrée peut être notée',
    statusCode: 409,
    code: 'conflict',
  );

  @override
  Future<Result<Order, Failure>> createOrder(CreateOrderInput input) =>
      _run(() => _remote.create(input));

  @override
  Future<Result<OrderPage, Failure>> listOrders({
    int page = 1,
    int limit = 20,
  }) => _run(() => _remote.list(page: page, limit: limit));

  @override
  Future<Result<Order, Failure>> orderDetail(String orderId) =>
      _run(() => _remote.detail(orderId));

  @override
  Future<Result<Order, Failure>> cancelOrder(
    String orderId, {
    String? reason,
  }) => _run(() => _remote.cancel(orderId, reason));

  @override
  Future<Result<Order, Failure>> rateOrder(
    String orderId, {
    required int score,
    String? comment,
  }) async {
    // Garde côté client : jamais d'appel réseau pour une commande non livrée.
    final current = await orderDetail(orderId);
    return switch (current) {
      FailureResult<Order, Failure>(:final failure) =>
        FailureResult<Order, Failure>(failure),
      Success<Order, Failure>(:final value) when !value.canRate =>
        const FailureResult<Order, Failure>(_notDelivered),
      Success<Order, Failure>() => _run(
        () => _remote.rate(orderId, score, comment),
      ),
    };
  }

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
