import '../../../../core/error/errors.dart';
import '../entities/order.dart';

/// Contrat Dart pur : la seule porte entre l'app et `POST/GET /orders`.
abstract interface class OrdersRepository {
  Future<Result<Order, Failure>> createOrder(CreateOrderInput input);

  Future<Result<OrderPage, Failure>> listOrders({int page = 1, int limit = 20});

  Future<Result<Order, Failure>> orderDetail(String orderId);

  Future<Result<Order, Failure>> cancelOrder(String orderId, {String? reason});

  Future<Result<Order, Failure>> rateOrder(
    String orderId, {
    required int score,
    String? comment,
  });

  /// Parcours invité : commande puis récupération optionnelle par le compte.
  Future<Result<GuestCheckoutResult, Failure>> createGuestOrder(
    CreateOrderInput input,
  );

  Future<Result<Order, Failure>> guestOrderDetail(
    String orderId,
    String accessToken,
  );

  Future<Result<Order, Failure>> guestCancelOrder(
    String orderId,
    String accessToken, {
    String? reason,
  });

  /// Attache les commandes invitées au compte connecté. Le nombre renvoyé
  /// correspond aux commandes réellement récupérées.
  Future<Result<int, Failure>> claimGuestOrders(List<String> tokens);
}
