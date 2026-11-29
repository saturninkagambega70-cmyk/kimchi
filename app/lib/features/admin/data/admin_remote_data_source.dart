import '../../../core/network/api_client.dart';
import '../../../core/network/api_error_mapper.dart';
import '../../restaurant_space/data/models/restaurant_operation_dto.dart';
import '../../restaurant_space/domain/entities/restaurant_operation.dart';
import '../domain/entities/admin_overview.dart';

/// Accès HTTP aux routes `/admin`. Aucun Dio ici : `ApiClient` mappe déjà les
/// erreurs en `Failure`, cette classe ne manipule que des maps JSON.
class AdminRemoteDataSource {
  const AdminRemoteDataSource(this._api);

  final ApiClient _api;

  Future<AdminOverview> overview() async {
    final json = await _api.getJson('/admin/overview', authenticated: true);
    final data =
        asStringKeyedMap(json['data']) ??
        (throw const FormatException(
          'Réponse API invalide : overview manquant',
        ));

    final byStatus = <String, int>{};
    final rawStatuses = data['ordersByStatus'];
    if (rawStatuses is Map) {
      for (final entry in rawStatuses.entries) {
        final count = _intOrNull(entry.value);
        if (count != null) byStatus['${entry.key}'] = count;
      }
    }

    return AdminOverview(
      restaurants: _int(data['restaurants']),
      menuItems: _int(data['menuItems']),
      users: _int(data['users']),
      ordersByStatus: Map.unmodifiable(byStatus),
      deliveredRevenueXof: _int(data['deliveredRevenueXof']),
    );
  }

  Future<RestaurantOperation> patchRestaurant(
    String id, {
    bool? acceptingOrders,
    String? name,
    int? minOrderXof,
  }) async {
    final json = await _api.patchJson(
      '/admin/restaurants/$id',
      data: <String, dynamic>{
        'acceptingOrders': ?acceptingOrders,
        'name': ?name,
        'minOrderXof': ?minOrderXof,
      },
      authenticated: true,
    );
    return RestaurantOperationDto.fromJson(json['data']);
  }

  static int _int(Object? value) => _intOrNull(value) ?? 0;

  static int? _intOrNull(Object? value) => switch (value) {
    final int v => v,
    final num v => v.toInt(),
    final String v => int.tryParse(v),
    _ => null,
  };
}
