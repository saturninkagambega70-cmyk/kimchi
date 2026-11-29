import '../../../../core/network/api_error_mapper.dart';
import '../../../orders/domain/entities/order.dart';
import '../../domain/entities/restaurant_operation.dart';

/// Frontière JSON ↔ entités de l'espace restaurant. Aucun Dio ici : la couche
/// réseau renvoie déjà des maps issues d'`ApiClient`.
abstract final class RestaurantOperationDto {
  static RestaurantOperation fromJson(Object? value) {
    final json = asStringKeyedMap(value) ?? const <String, dynamic>{};
    final accepting = json['acceptingOrders'];
    return RestaurantOperation(
      id: _text(json['_id'] ?? json['id']),
      name: _text(json['name']),
      acceptingOrders: accepting is bool ? accepting : true,
      minOrderXof: _int(json['minOrderXof']),
    );
  }

  /// Écriture API des statuts (`picked_up` côté serveur, `pickedUp` en Dart).
  /// Aucun statut inventé : la machine à états reste celle de l'API.
  static String statusWire(OrderStatus status) => switch (status) {
    OrderStatus.placed => 'placed',
    OrderStatus.accepted => 'accepted',
    OrderStatus.preparing => 'preparing',
    OrderStatus.ready => 'ready',
    OrderStatus.pickedUp => 'picked_up',
    OrderStatus.delivered => 'delivered',
    OrderStatus.cancelled => 'cancelled',
  };

  static String _text(Object? value, {String fallback = ''}) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  static int _int(Object? value, {int fallback = 0}) => switch (value) {
    final int v => v,
    final num v => v.toInt(),
    final String v => int.tryParse(v) ?? fallback,
    _ => fallback,
  };
}
