import '../../../../core/error/errors.dart';
import '../../../orders/domain/entities/order.dart';
import '../entities/restaurant_menu.dart';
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

  /// Menu : catégories et plats du restaurant courant. Aucune méthode
  /// n'accepte un `restaurantId` venant du client de l'API autre que celui
  /// attaché au compte (contrôlé côté serveur par `assertRestaurantAccess`).
  Future<Result<List<MenuCategory>, Failure>> categories(String restaurantId);

  Future<Result<List<MenuItem>, Failure>> items(String restaurantId);

  Future<Result<MenuCategory, Failure>> createCategory(
    String restaurantId,
    String name,
  );

  Future<Result<MenuItem, Failure>> createItem(
    String restaurantId,
    MenuItemInput input,
  );

  Future<Result<MenuItem, Failure>> updateItem(
    String restaurantId,
    String itemId,
    Map<String, dynamic> body,
  );

  Future<Result<void, Failure>> deleteItem(String restaurantId, String itemId);
}
