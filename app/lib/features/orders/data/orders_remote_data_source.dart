import '../../../core/network/api_client.dart';
import '../domain/entities/order.dart';
import 'models/order_dto.dart';

/// Accès HTTP aux routes `/orders`. Tout Dio reste dans [ApiClient] : cette
/// classe ne voit que des `Map<String, dynamic>` et lève des `Failure`.
class OrdersRemoteDataSource {
  const OrdersRemoteDataSource(this._api);

  final ApiClient _api;

  static const guestTokenHeader = 'X-Guest-Token';

  static Map<String, String> _guestHeaders(String token) => <String, String>{
    guestTokenHeader: token,
  };

  Future<Order> create(CreateOrderInput input) async {
    final json = await _api.postJson(
      '/orders',
      data: OrderDto.requestBody(input),
      authenticated: true,
    );
    return _one(json);
  }

  Future<OrderPage> list({int page = 1, int limit = 20}) async {
    final json = await _api.getJson(
      '/orders?page=$page&limit=$limit',
      authenticated: true,
    );
    return OrderDto.pageFromJson(json);
  }

  Future<Order> detail(String orderId) async {
    final json = await _api.getJson('/orders/$orderId', authenticated: true);
    return _one(json);
  }

  Future<Order> cancel(String orderId, String? reason) async {
    final json = await _api.postJson(
      '/orders/$orderId/cancel',
      data: reason == null || reason.trim().isEmpty
          ? null
          : {'reason': reason.trim()},
      authenticated: true,
    );
    return _one(json);
  }

  Future<Order> rate(String orderId, int score, String? comment) async {
    final json = await _api.postJson(
      '/orders/$orderId/rating',
      data: <String, dynamic>{
        'score': score,
        if (comment != null && comment.trim().isNotEmpty)
          'comment': comment.trim(),
      },
      authenticated: true,
    );
    return _one(json);
  }

  Future<GuestCheckoutResult> createGuest(CreateOrderInput input) async {
    final json = await _api.postJson(
      '/orders/guest',
      data: OrderDto.requestBody(input),
    );
    final token = json['guestToken']?.toString().trim() ?? '';
    if (token.isEmpty) {
      throw const FormatException('Réponse API invalide : jeton invité manquant');
    }
    return GuestCheckoutResult(order: _one(json), accessToken: token);
  }

  Future<Order> guestDetail(String orderId, String token) async {
    final json = await _api.getJson(
      '/orders/guest/$orderId',
      headers: _guestHeaders(token),
    );
    return _one(json);
  }

  Future<Order> guestCancel(
    String orderId,
    String token,
    String? reason,
  ) async {
    final json = await _api.postJson(
      '/orders/guest/$orderId/cancel',
      data: reason == null || reason.trim().isEmpty
          ? null
          : {'reason': reason.trim()},
      headers: _guestHeaders(token),
    );
    return _one(json);
  }

  Future<int> claim(List<String> tokens) async {
    final json = await _api.postJson(
      '/auth/claim',
      data: {'guestTokens': tokens},
      authenticated: true,
    );
    final claimed = json['claimed'];
    if (claimed is int) return claimed;
    if (claimed is num) return claimed.toInt();
    if (claimed is String) return int.tryParse(claimed) ?? 0;
    return 0;
  }

  Order _one(Map<String, dynamic> json) {
    final data = json['data'];
    if (data is! Map) {
      throw const FormatException('Réponse API invalide : commande manquante');
    }
    return OrderDto.fromJson(
      data is Map<String, dynamic>
          ? data
          : data.map((key, value) => MapEntry<String, dynamic>('$key', value)),
    );
  }
}
