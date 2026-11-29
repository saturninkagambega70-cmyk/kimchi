import '../../../../core/error/errors.dart';
import '../../../orders/domain/entities/order.dart';
import '../entities/restaurant_operation.dart';

/// Contrat Dart pur de l'espace restaurant : file des commandes, transitions
/// de statut et réglages du restaurant. Aucune exception ne franchit cette
/// frontière — tout est `Result<T, Failure>`.
abstract interface class RestaurantSpaceRepository {
  Future<Result<OrderPage, Failure>> orders({
    String? restaurantId,
    int page = 1,
    int limit = 20,
  });

  Future<Result<Order, Failure>> transitionStatus(
    String orderId,
    OrderStatus status,
  );

  Future<Result<RestaurantOperation, Failure>> operation(String restaurantId);

  Future<Result<RestaurantOperation, Failure>> setAcceptingOrders(
    String restaurantId,
    bool value,
  );

  Future<Result<RestaurantOperation, Failure>> setMinOrderXof(
    String restaurantId,
    int valueXof,
  );
}
