import '../../domain/entities/catalog_entities.dart';

/// DTO JSON ↔ entités du catalogue. Toute anomalie de forme lève
/// `FormatException` ; le repository la convertit en `Failure` dans `data/`.

Map<String, dynamic>? asMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((key, value) => MapEntry<String, dynamic>('$key', value));
  }
  return null;
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key]?.toString();
  if (value == null || value.isEmpty) {
    throw FormatException('Champ $key manquant');
  }
  return value;
}

int _int(Object? value, {int fallback = 0}) => value is num
    ? value.round()
    : (int.tryParse(value?.toString() ?? '') ?? fallback);

double _double(Object? value, {double fallback = 0}) => value is num
    ? value.toDouble()
    : (double.tryParse(value?.toString() ?? '') ?? fallback);

bool _bool(Object? value, {bool fallback = false}) => value is bool
    ? value
    : (bool.tryParse(value?.toString() ?? '') ??
          switch (value?.toString().toLowerCase()) {
            '1' || 'true' => true,
            '0' || 'false' => false,
            _ => fallback,
          });

List<dynamic> _list(Object? value) => value is List ? value : const [];

String? _optionalString(Object? value) {
  final text = value?.toString();
  return text == null || text.isEmpty ? null : text;
}

class ZoneModel {
  const ZoneModel(this._json);

  final Map<String, dynamic> _json;

  factory ZoneModel.fromJson(Map<String, dynamic> json) => ZoneModel(json);

  Zone toEntity() => Zone(
    id: _requiredString(_json, 'id'),
    name: _optionalString(_json['name']) ?? _requiredString(_json, 'id'),
    centerLat: _double(_json['centerLat']),
    centerLng: _double(_json['centerLng']),
    radiusKm: _double(_json['radiusKm'], fallback: 5),
  );

  Map<String, dynamic> toJson() => Map<String, dynamic>.from(_json);
}

class RestaurantModelDto {
  const RestaurantModelDto(this._json);

  final Map<String, dynamic> _json;

  factory RestaurantModelDto.fromJson(Map<String, dynamic> json) =>
      RestaurantModelDto(json);

  /// `openNow` est calculé côté API (`isOpenNow`) : on le respecte, avec un
  /// calcul local de repli uniquement si le champ est absent (vieux cache).
  Restaurant toEntity() {
    final accepting = _bool(_json['acceptingOrders'], fallback: true);
    final openHour = _int(_json['openHourMinutes'], fallback: 480);
    final closeHour = _int(_json['closeHourMinutes'], fallback: 1320);
    final openNow = _json.containsKey('openNow')
        ? _bool(_json['openNow'])
        : accepting &&
              DateTime.now().hour * 60 + DateTime.now().minute >= openHour &&
              DateTime.now().hour * 60 + DateTime.now().minute < closeHour;
    return Restaurant(
      id:
          _optionalString(_json['_id']) ??
          _optionalString(_json['id']) ??
          _requiredString(_json, '_id'),
      name: _requiredString(_json, 'name'),
      zoneId: _requiredString(_json, 'zoneId'),
      address: _optionalString(_json['address']) ?? '',
      phone: _optionalString(_json['phone']),
      photos: _list(_json['photos'])
          .map((photo) => photo.toString())
          .where((photo) => photo.isNotEmpty)
          .toList(growable: false),
      openHourMinutes: openHour,
      closeHourMinutes: closeHour,
      minOrderXof: _int(_json['minOrderXof'], fallback: 1000),
      deliveryFeeXof: _int(_json['deliveryFeeXof'], fallback: 500),
      prepTimeMin: _int(_json['prepTimeMin'], fallback: 20),
      acceptingOrders: accepting,
      openNow: openNow,
      ratingAvg: _double(_json['ratingAvg']),
      ratingCount: _int(_json['ratingCount']),
    );
  }

  Map<String, dynamic> toJson() => Map<String, dynamic>.from(_json);
}

class MenuCategoryModelDto {
  const MenuCategoryModelDto(this._json);

  final Map<String, dynamic> _json;

  factory MenuCategoryModelDto.fromJson(Map<String, dynamic> json) =>
      MenuCategoryModelDto(json);

  MenuCategory toEntity() => MenuCategory(
    id: (_json['_id'] ?? _json['id'] ?? '').toString(),
    restaurantId: (_json['restaurantId'] ?? '').toString(),
    name: _requiredString(_json, 'name'),
    sortOrder: _int(_json['sortOrder']),
  );
}

class MenuItemModelDto {
  const MenuItemModelDto(this._json);

  final Map<String, dynamic> _json;

  factory MenuItemModelDto.fromJson(Map<String, dynamic> json) =>
      MenuItemModelDto(json);

  MenuItem toEntity() => MenuItem(
    id: (_json['_id'] ?? _json['id'] ?? '').toString(),
    restaurantId: (_json['restaurantId'] ?? '').toString(),
    categoryId: (_json['categoryId'] ?? '').toString(),
    name: _requiredString(_json, 'name'),
    description: _optionalString(_json['description']) ?? '',
    priceXof: _int(_json['priceXof']),
    available: _bool(_json['available'], fallback: true),
    photo: _optionalString(_json['photo']),
    ingredients: _list(
      _json['ingredients'],
    ).map((ingredient) => ingredient.toString()).toList(growable: false),
  );
}

RestaurantPage restaurantPageFromJson(Map<String, dynamic> json) {
  final data = _list(json['data']);
  final restaurants = <Restaurant>[];
  for (final entry in data) {
    final map = asMap(entry);
    if (map == null) continue;
    restaurants.add(RestaurantModelDto.fromJson(map).toEntity());
  }
  final meta = asMap(json['meta']) ?? const <String, dynamic>{};
  return RestaurantPage(
    items: restaurants,
    page: _int(meta['page'], fallback: 1),
    limit: _int(meta['limit'], fallback: 20),
    total: _int(meta['total']),
  );
}

Map<String, dynamic> restaurantPageToJson(RestaurantPage page) => {
  'data': page.items
      .map(
        (r) => <String, dynamic>{
          '_id': r.id,
          'name': r.name,
          'zoneId': r.zoneId,
          'address': r.address,
          'phone': r.phone,
          'photos': r.photos,
          'openHourMinutes': r.openHourMinutes,
          'closeHourMinutes': r.closeHourMinutes,
          'minOrderXof': r.minOrderXof,
          'deliveryFeeXof': r.deliveryFeeXof,
          'prepTimeMin': r.prepTimeMin,
          'acceptingOrders': r.acceptingOrders,
          'openNow': r.openNow,
          'ratingAvg': r.ratingAvg,
          'ratingCount': r.ratingCount,
        },
      )
      .toList(),
  'meta': {'page': page.page, 'limit': page.limit, 'total': page.total},
};

List<Zone> zonesFromJson(Map<String, dynamic> json) {
  final result = <Zone>[];
  for (final entry in _list(json['data'])) {
    final map = asMap(entry);
    if (map != null) result.add(ZoneModel.fromJson(map).toEntity());
  }
  return result;
}

List<MenuItem> menuItemsFromJson(Map<String, dynamic> json) {
  final result = <MenuItem>[];
  for (final entry in _list(json['data'])) {
    final map = asMap(entry);
    if (map != null) result.add(MenuItemModelDto.fromJson(map).toEntity());
  }
  return result;
}
