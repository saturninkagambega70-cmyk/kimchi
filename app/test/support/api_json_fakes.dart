import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'package:kimchi_client/features/catalog/data/models/catalog_models.dart';
import 'package:kimchi_client/features/catalog/domain/entities/catalog_entities.dart';
import 'package:kimchi_client/features/orders/data/models/order_dto.dart';
import 'package:kimchi_client/features/orders/domain/entities/order.dart';
import 'package:kimchi_client/features/restaurant/domain/entities/restaurant_detail.dart';

/// Formes JSON réellement renvoyées par l'API seedée (voir
/// `api/src/modules/catalog/catalog.routes.ts` et `order.routes.ts`) : IDs
/// Mongo `_id`/ObjectId, enveloppe `data` (liste ou objet) et `meta`.
const apiRestaurantId = '6650a1b2c3d4e5f60718293a';
const apiSecondRestaurantId = '6650a1b2c3d4e5f60718293b';
const apiMenuItemId = '6650c1b2c3d4e5f60718293c';
const apiCategoryId = '6650b1b2c3d4e5f60718293d';
const apiOrderId = '6650d1b2c3d4e5f60718293e';

Map<String, dynamic> apiZoneJson() => <String, dynamic>{
  'id': 'ouaga-2000',
  'name': 'Ouaga 2000',
  'centerLat': 12.3651,
  'centerLng': -1.5419,
  'radiusKm': 5,
  'active': true,
};

Map<String, dynamic> apiRestaurantJson() => <String, dynamic>{
  '_id': apiRestaurantId,
  'zoneId': 'ouaga-2000',
  'name': 'Chez Awa',
  'address': 'Av. Kwame Nkrumah',
  'phone': '+22670000000',
  'photos': <String>[],
  'openHourMinutes': 480,
  'closeHourMinutes': 1320,
  'minOrderXof': 1000,
  'prepTimeMin': 20,
  'deliveryFeeXof': 500,
  'acceptingOrders': true,
  'ratingAvg': 0,
  'ratingCount': 0,
  'createdAt': '2026-11-29T00:00:00.000Z',
  'updatedAt': '2026-11-29T00:00:00.000Z',
  'openNow': true,
};

Map<String, dynamic> apiMenuCategoryJson() => <String, dynamic>{
  '_id': apiCategoryId,
  'restaurantId': apiRestaurantId,
  'name': 'Plats',
  'sortOrder': 0,
  'active': true,
};

Map<String, dynamic> apiMenuItemJson() => <String, dynamic>{
  '_id': apiMenuItemId,
  'restaurantId': apiRestaurantId,
  'categoryId': apiCategoryId,
  'name': 'Riz gras',
  'description': 'Riz aux tomates, viande et légumes',
  'priceXof': 1500,
  'available': true,
  'ingredients': <String>['Riz', 'Tomates'],
};

Map<String, dynamic> apiZonesJson() => <String, dynamic>{
  'data': <Map<String, dynamic>>[apiZoneJson()],
};

Map<String, dynamic> apiRestaurantsPageJson() => <String, dynamic>{
  'data': <Map<String, dynamic>>[apiRestaurantJson()],
  'meta': <String, dynamic>{'page': 1, 'limit': 20, 'total': 1},
};

Map<String, dynamic> apiRestaurantDetailJson() => <String, dynamic>{
  'data': <String, dynamic>{
    ...apiRestaurantJson(),
    'menu': <String, dynamic>{
      'categories': <Map<String, dynamic>>[apiMenuCategoryJson()],
      'items': <Map<String, dynamic>>[apiMenuItemJson()],
    },
  },
};

Map<String, dynamic> apiOrderJson() => <String, dynamic>{
  '_id': apiOrderId,
  'orderNumber': 'KH-20261129-0001-123',
  'customerId': '6650e1b2c3d4e5f60718293f',
  'restaurantId': apiRestaurantId,
  'items': <Map<String, dynamic>>[
    <String, dynamic>{
      'menuItemId': apiMenuItemId,
      'name': 'Riz gras',
      'qty': 1,
      'unitPriceXof': 1500,
    },
  ],
  'status': 'delivered',
  'fulfillmentMode': 'delivery',
  'paymentMethod': 'cash',
  'subtotalXof': 1500,
  'deliveryFeeXof': 500,
  'totalXof': 2000,
  'placedAt': '2026-11-29T12:00:00.000Z',
  'statusHistory': <Map<String, dynamic>>[
    <String, dynamic>{'status': 'placed', 'at': '2026-11-29T12:00:00.000Z'},
    <String, dynamic>{'status': 'delivered', 'at': '2026-11-29T12:40:00.000Z'},
  ],
};

Map<String, dynamic> apiOrdersPageJson() => <String, dynamic>{
  'data': <Map<String, dynamic>>[apiOrderJson()],
  'meta': <String, dynamic>{'page': 1, 'limit': 20, 'total': 1},
};

/// Adaptateur Dio hors ligne : aucune requête réelle, mais exactement les
/// enveloppes de l'API — le parsing est donc testé sur la forme de production.
class ApiShapeAdapter implements HttpClientAdapter {
  final List<String> calls = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    calls.add('${options.method} $path');
    final id = path.split('/').last;
    Object? body;
    if (path.endsWith('/zones')) {
      body = apiZonesJson();
    } else if (path.endsWith('/orders')) {
      body = apiOrdersPageJson();
    } else if (path.endsWith('/restaurants')) {
      body = apiRestaurantsPageJson();
    } else if (id == apiRestaurantId) {
      body = apiRestaurantDetailJson();
    } else {
      return ResponseBody.fromString(
        jsonEncode(<String, dynamic>{
          'error': <String, dynamic>{
            'code': 'not_found',
            'message': 'Restaurant introuvable',
          },
        }),
        404,
        headers: const <String, List<String>>{
          'content-type': <String>['application/json'],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: const <String, List<String>>{
        'content-type': <String>['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// Les mêmes JSON, convertis en entités du domaine : les tests widget
/// manipulateent ainsi exactement les valeurs que `data/` produit en prod.
Zone apiZoneEntity() => ZoneModel.fromJson(apiZoneJson()).toEntity();

Restaurant apiRestaurantEntity() =>
    RestaurantModelDto.fromJson(apiRestaurantJson()).toEntity();

MenuItem apiMenuItemEntity() =>
    MenuItemModelDto.fromJson(apiMenuItemJson()).toEntity();

MenuCategory apiMenuCategoryEntity() =>
    MenuCategoryModelDto.fromJson(apiMenuCategoryJson()).toEntity();

RestaurantDetail apiRestaurantDetailEntity() => RestaurantDetail(
  restaurant: apiRestaurantEntity(),
  categories: [apiMenuCategoryEntity()],
  items: [apiMenuItemEntity()],
);

Order apiOrderEntity() => OrderDto.fromJson(apiOrderJson());
