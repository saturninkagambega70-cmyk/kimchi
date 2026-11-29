import '../../../core/network/api_client.dart';
import '../../../core/network/api_error_mapper.dart';
import '../../orders/data/models/order_dto.dart';
import '../../orders/domain/entities/order.dart';
import '../domain/entities/restaurant_operation.dart';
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

  Order _oneOrder(Object? value) {
    final map =
        asStringKeyedMap(value) ??
        (throw const FormatException(
          'Réponse API invalide : commande manquante',
        ));
    return OrderDto.fromJson(map);
  }
}
