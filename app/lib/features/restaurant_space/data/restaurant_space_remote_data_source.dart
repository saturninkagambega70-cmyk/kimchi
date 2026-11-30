import '../../../core/network/api_client.dart';
import '../../../core/network/api_error_mapper.dart';
import '../../orders/data/models/order_dto.dart';
import '../../orders/domain/entities/order.dart';
import '../domain/entities/restaurant_menu.dart';
import '../domain/entities/restaurant_operation.dart';
import 'models/restaurant_menu_dto.dart';
import 'models/restaurant_operation_dto.dart';

/// Accès HTTP de l'espace restaurant. Tout Dio reste dans [ApiClient] : cette
/// classe ne voit que des maps JSON et lève des `Failure`.
class RestaurantSpaceRemoteDataSource {
  const RestaurantSpaceRemoteDataSource(this._api);

  final ApiClient _api;

  /// GET `/orders` — le scope par rôle est appliqué par l'API ; le
  /// `restaurantId` n'est qu'un filtre supplémentaire pour un admin.
  Future<OrderPage> orders({
    String? restaurantId,
    int page = 1,
    int limit = 20,
  }) async {
    final path = StringBuffer('/orders?page=$page&limit=$limit');
    if (restaurantId != null && restaurantId.isNotEmpty) {
      path.write('&restaurantId=${Uri.encodeQueryComponent(restaurantId)}');
    }
    final json = await _api.getJson(path.toString(), authenticated: true);
    return OrderDto.pageFromJson(json);
  }

  /// PATCH `/orders/:id/status` — statut exact attendu par l'API.
  Future<Order> transitionStatus(String orderId, OrderStatus status) async {
    final json = await _api.patchJson(
      '/orders/$orderId/status',
      data: {'status': RestaurantOperationDto.statusWire(status)},
      authenticated: true,
    );
    return _oneOrder(json['data']);
  }

  Future<RestaurantOperation> operation(String restaurantId) async {
    final json = await _api.getJson('/restaurants/$restaurantId');
    return RestaurantOperationDto.fromJson(json['data']);
  }

  Future<RestaurantOperation> patchRestaurant(
    String restaurantId,
    Map<String, dynamic> data,
  ) async {
    final json = await _api.patchJson(
      '/restaurants/$restaurantId',
      data: data,
      authenticated: true,
    );
    return RestaurantOperationDto.fromJson(json['data']);
  }

  /// Menu du restaurant — le `:id` de l'URL vient toujours du JWT du compte
  /// (ou d'un admin), jamais d'un champ modifiable par l'UI.
  Future<List<MenuCategory>> categories(String restaurantId) async {
    final json = await _api.getJson(
      '/restaurants/$restaurantId/menu/categories',
      authenticated: true,
    );
    return RestaurantMenuDto.list(
      json['data'],
      RestaurantMenuDto.categoryFromJson,
    );
  }

  Future<List<MenuItem>> items(
    String restaurantId, {
    String? categoryId,
  }) async {
    final query = categoryId == null || categoryId.isEmpty
        ? ''
        : '?categoryId=${Uri.encodeQueryComponent(categoryId)}';
    final json = await _api.getJson(
      '/restaurants/$restaurantId/menu/items$query',
      authenticated: true,
    );
    return RestaurantMenuDto.list(json['data'], RestaurantMenuDto.itemFromJson);
  }

  Future<MenuCategory> createCategory(String restaurantId, String name) async {
    final json = await _api.postJson(
      '/restaurants/$restaurantId/menu/categories',
      data: RestaurantMenuDto.categoryBody(name),
      authenticated: true,
    );
    return RestaurantMenuDto.categoryFromJson(json['data']);
  }

  Future<MenuItem> createItem(String restaurantId, MenuItemInput input) async {
    final json = await _api.postJson(
      '/restaurants/$restaurantId/menu/items',
      data: input.toBody(),
      authenticated: true,
    );
    return RestaurantMenuDto.itemFromJson(json['data']);
  }

  Future<MenuItem> updateItem(
    String restaurantId,
    String itemId,
    Map<String, dynamic> body,
  ) async {
    final json = await _api.patchJson(
      '/restaurants/$restaurantId/menu/items/$itemId',
      data: body,
      authenticated: true,
    );
    return RestaurantMenuDto.itemFromJson(json['data']);
  }

  Future<void> deleteItem(String restaurantId, String itemId) async {
    await _api.deleteVoid(
      '/restaurants/$restaurantId/menu/items/$itemId?permanent=true',
      authenticated: true,
    );
  }

  Order _oneOrder(Object? value) {
    final map =
        asStringKeyedMap(value) ??
        (throw const FormatException(
          'Réponse API invalide : commande manquante',
        ));
    return OrderDto.fromJson(map);
  }
}
