import '../../../core/error/errors.dart';
import '../../../core/network/token_storage.dart';
import '../domain/entities/order.dart';
import '../domain/repositories/orders_repository.dart';
import 'orders_remote_data_source.dart';

class OrdersRepositoryImpl implements OrdersRepository {
  const OrdersRepositoryImpl(this._remote, {this.tokenStorage});

  final OrdersRemoteDataSource _remote;

  /// Stockage des jetons des commandes invitées. Il est optionnel pour ne pas
  /// casser les tests qui injectent un faux repository, mais l'application
  /// réelle doit toujours le fournir : sans lui, le suivi invité serait perdu
  /// au redémarrage.
  final TokenStorage? tokenStorage;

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

  @override
  Future<Result<GuestCheckoutResult, Failure>> createGuestOrder(
    CreateOrderInput input,
  ) async {
    final result = await _run(() => _remote.createGuest(input));
    final storage = tokenStorage;
    final value = result.valueOrNull;
    if (storage != null && value != null) {
      await storage.saveGuestOrderToken(value.order.id, value.accessToken);
    }
    return result;
  }

  @override
  Future<Result<Order, Failure>> guestOrderDetail(
    String orderId,
    String accessToken,
  ) => _run(() => _remote.guestDetail(orderId, accessToken));

  @override
  Future<Result<Order, Failure>> guestCancelOrder(
    String orderId,
    String accessToken, {
    String? reason,
  }) => _run(() => _remote.guestCancel(orderId, accessToken, reason));

  @override
  Future<Result<int, Failure>> claimGuestOrders(List<String> tokens) async {
    final result = await _run(() => _remote.claim(tokens));
    // Les jetons sont consommés après récupération : ceux que le serveur n'a
    // pas reconnus seraient de toute façon inutilisables.
    if (result.isSuccess && tokenStorage != null) {
      await tokenStorage!.clearGuestOrderTokens();
    }
    return result;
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
