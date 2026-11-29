import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/network/api_client.dart';
import 'package:kimchi_client/core/network/token_storage.dart';
import 'package:kimchi_client/features/catalog/data/catalog_remote_data_source.dart';
import 'package:kimchi_client/features/orders/data/orders_remote_data_source.dart';
import 'package:kimchi_client/features/restaurant/data/restaurant_remote_data_source.dart';

import '../support/api_json_fakes.dart';

/// Les bugs vus en Chrome venaient d'un décalage supposé entre `_id` / `id` /
/// `slug` et l'enveloppe `data`. Ces tests parcourent les vraies formes JSON
/// de l'API seedée à travers le HTTP client complet (Dio inclus), avec un
/// adaptateur hors ligne — pas un mock de repository.
void main() {
  late ApiShapeAdapter adapter;
  late ApiClient api;

  setUp(() {
    adapter = ApiShapeAdapter();
    api = ApiClient(
      baseUrl: 'http://localhost:4000',
      tokenStorage: InMemoryTokenStorage(),
      httpClientAdapter: adapter,
    );
  });

  test(
    'GET /restaurants : ObjectId 24 hex dans enveloppe data + meta',
    () async {
      final page = await CatalogRemoteDataSource(
        api,
      ).restaurants(zoneId: 'ouaga-2000');

      expect(page.items, hasLength(1));
      expect(page.items.single.id, apiRestaurantId);
      expect(
        RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(page.items.single.id),
        isTrue,
      );
      expect(page.items.single.name, 'Chez Awa');
      expect(page.total, 1);
      expect(adapter.calls, contains('GET /api/v1/restaurants'));
    },
  );

  test('GET /restaurants/:id : détail et menu avec le même ObjectId', () async {
    final detail = await RestaurantRemoteDataSource(
      api,
    ).detail(apiRestaurantId);

    expect(detail.restaurant.id, apiRestaurantId);
    expect(detail.restaurant.name, 'Chez Awa');
    expect(detail.categories.single.id, apiCategoryId);
    expect(detail.items.single.id, apiMenuItemId);
    expect(detail.items.single.priceXof, 1500);
    expect(adapter.calls, contains('GET /api/v1/restaurants/$apiRestaurantId'));
  });

  test(
    'GET /orders : enveloppe data, prix XOF entiers du snapshot serveur',
    () async {
      final page = await OrdersRemoteDataSource(api).list();

      expect(page.items, hasLength(1));
      expect(page.items.single.id, apiOrderId);
      expect(page.items.single.restaurantId, apiRestaurantId);
      expect(page.items.single.items.single.menuItemId, apiMenuItemId);
      expect(page.items.single.items.single.unitPriceXof, 1500);
      expect(page.items.single.totalXof, 2000);
      expect(adapter.calls, contains('GET /api/v1/orders'));
    },
  );
}
