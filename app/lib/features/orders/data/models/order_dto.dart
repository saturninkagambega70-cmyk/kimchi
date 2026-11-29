import '../../../../core/data/catalog.dart';
import '../../../../core/network/api_error_mapper.dart';
import '../../domain/entities/order.dart';

/// Frontière JSON ↔ entités. Aucun Dio ici : la couche réseau renvoie déjà
/// des maps issues d'`ApiClient`, où le mapping d'erreurs a eu lieu.
abstract final class OrderDto {
  static Order fromJson(Map<String, dynamic> json) {
    final id = _text(json['_id'] ?? json['id']);
    final restaurantId = _text(json['restaurantId']);
    final items = _items(json['items']);
    final status = _status(json['status']);
    final placedAt =
        _date(json['placedAt']) ?? _date(json['createdAt']) ?? DateTime.now();
    final history = _history(json['statusHistory']);
    if (history.isEmpty) {
      history.add(OrderCheckpoint(status: status, at: placedAt));
    }
    final subtotal = _int(
      json['subtotalXof'],
      fallback: items.fold(0, (s, i) => s + i.totalXof),
    );
    final fee = _int(json['deliveryFeeXof']);
    final total = _int(json['totalXof'], fallback: subtotal + fee);
    final fulfillment = _text(json['fulfillmentMode']) == 'pickup'
        ? FulfillmentMode.pickup
        : FulfillmentMode.delivery;
    final payment = _text(json['paymentMethod']) == 'cash'
        ? PaymentMethod.cash
        : PaymentMethod.mobileMoney;
    final ratingMap = asStringKeyedMap(json['rating']);
    final ratingScore = ratingMap == null
        ? null
        : _intOrNull(ratingMap['score']);
    return Order(
      id: id,
      orderNumber: _text(json['orderNumber'], fallback: id),
      restaurantId: restaurantId,
      restaurantName: Catalog.restaurantById(restaurantId)?.name ?? '',
      items: items,
      status: status,
      fulfillmentMode: fulfillment,
      paymentMethod: payment,
      subtotalXof: subtotal,
      deliveryFeeXof: fee,
      totalXof: total,
      placedAt: placedAt,
      statusHistory: List.unmodifiable(history),
      address: _optionalText(json['address']),
      contactName: _optionalText(json['contactName']),
      contactPhone: _optionalText(json['contactPhone']),
      cancelReason: _optionalText(json['cancelReason']),
      rating: ratingScore == null
          ? null
          : OrderRating(
              score: ratingScore,
              comment: _optionalText(ratingMap!['comment']),
              at: _date(ratingMap['at']),
            ),
    );
  }

  static OrderPage pageFromJson(Map<String, dynamic> json) {
    final raw = json['data'];
    final items = <Order>[];
    if (raw is List) {
      for (final entry in raw) {
        final map = asStringKeyedMap(entry);
        if (map != null) items.add(fromJson(map));
      }
    }
    final meta = asStringKeyedMap(json['meta']) ?? const <String, dynamic>{};
    return OrderPage(
      items: List.unmodifiable(items),
      page: _int(meta['page'], fallback: 1),
      limit: _int(meta['limit'], fallback: items.length),
      total: _int(meta['total'], fallback: items.length),
    );
  }

  static Map<String, dynamic> requestBody(CreateOrderInput input) => {
    'restaurantId': input.restaurantId,
    'items': input.items
        .map(
          (item) => <String, dynamic>{
            'menuItemId': item.menuItemId,
            'qty': item.qty,
            if (item.note != null && item.note!.trim().isNotEmpty)
              'note': item.note!.trim(),
          },
        )
        .toList(),
    'fulfillmentMode': switch (input.fulfillmentMode) {
      FulfillmentMode.delivery => 'delivery',
      FulfillmentMode.pickup => 'pickup',
    },
    if (input.address != null && input.address!.trim().isNotEmpty)
      'address': input.address!.trim(),
    if (input.contactName != null && input.contactName!.trim().isNotEmpty)
      'contactName': input.contactName!.trim(),
    if (input.contactPhone != null && input.contactPhone!.trim().isNotEmpty)
      'contactPhone': input.contactPhone!.trim(),
    'paymentMethod': switch (input.paymentMethod) {
      PaymentMethod.cash => 'cash',
      PaymentMethod.mobileMoney => 'mobile_money',
    },
  };

  static List<OrderItem> _items(Object? value) {
    final items = <OrderItem>[];
    if (value is! List) return List.unmodifiable(items);
    for (final entry in value) {
      final map = asStringKeyedMap(entry);
      if (map == null) continue;
      items.add(
        OrderItem(
          menuItemId: _text(map['menuItemId']),
          name: _text(map['name']),
          qty: _int(map['qty'], fallback: 1),
          unitPriceXof: _int(map['unitPriceXof']),
          note: _optionalText(map['note']),
        ),
      );
    }
    return List.unmodifiable(items);
  }

  static List<OrderCheckpoint> _history(Object? value) {
    final events = <OrderCheckpoint>[];
    if (value is! List) return events;
    for (final entry in value) {
      final map = asStringKeyedMap(entry);
      if (map == null) continue;
      final at = _date(map['at']);
      if (at == null) continue;
      events.add(
        OrderCheckpoint(
          status: _status(map['status']),
          at: at,
          by: _optionalText(map['by']),
        ),
      );
    }
    events.sort((a, b) => a.at.compareTo(b.at));
    return events;
  }

  static OrderStatus _status(Object? value) => switch (_text(value)) {
    'accepted' => OrderStatus.accepted,
    'preparing' => OrderStatus.preparing,
    'ready' => OrderStatus.ready,
    'picked_up' => OrderStatus.pickedUp,
    'delivered' => OrderStatus.delivered,
    'cancelled' => OrderStatus.cancelled,
    _ => OrderStatus.placed,
  };

  static DateTime? _date(Object? value) {
    if (value is DateTime) return value;
    if (value is! String || value.isEmpty) return null;
    return DateTime.tryParse(value)?.toLocal();
  }

  static String _text(Object? value, {String fallback = ''}) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  static String? _optionalText(Object? value) {
    final text = _text(value);
    return text.isEmpty ? null : text;
  }

  static int _int(Object? value, {int fallback = 0}) =>
      _intOrNull(value) ?? fallback;

  static int? _intOrNull(Object? value) => switch (value) {
    final int v => v,
    final num v => v.toInt(),
    final String v => int.tryParse(v),
    _ => null,
  };
}
