import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/features/catalog/domain/entities/catalog_entities.dart';
import 'package:kimchi_client/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:kimchi_client/features/restaurant/domain/entities/restaurant_detail.dart';
import 'package:kimchi_client/features/restaurant/domain/repositories/restaurant_repository.dart';

/// Données de test minuscules et déterministes : les mêmes objets sont
/// réutilisés par les bloc_tests du catalogue et du restaurant.

const testZone = Zone(
  id: 'ouaga-2000',
  name: 'Ouaga 2000',
  centerLat: 12.35,
  centerLng: -1.53,
  radiusKm: 5,
);

const testRestaurant = Restaurant(
  id: 'rest_chez_awa',
  name: 'Chez Awa',
  zoneId: 'ouaga-2000',
  address: 'Ouaga 2000',
  phone: '+22670000000',
  photos: ['assets/photos/attiapie.jpg'],
  openHourMinutes: 480,
  closeHourMinutes: 1320,
  minOrderXof: 2000,
  deliveryFeeXof: 500,
  prepTimeMin: 25,
  acceptingOrders: true,
  openNow: true,
);

const cachedRestaurant = Restaurant(
  id: 'rest_cache',
  name: 'Ancienne liste',
  zoneId: 'ouaga-2000',
  address: '',
  phone: null,
  photos: [],
  openHourMinutes: 480,
  closeHourMinutes: 1320,
  minOrderXof: 1500,
  deliveryFeeXof: 500,
  prepTimeMin: 20,
  acceptingOrders: true,
  openNow: true,
);

const testCategory = MenuCategory(
  id: 'cat_plats',
  restaurantId: 'rest_chez_awa',
  name: 'Plats',
  sortOrder: 1,
);

const testItem = MenuItem(
  id: 'item_awa_riz',
  restaurantId: 'rest_chez_awa',
  categoryId: 'cat_plats',
  name: 'Riz gras',
  description: 'Riz gras aux légumes',
  priceXof: 2500,
  available: true,
  photo: 'assets/photos/riz_gras.jpg',
  ingredients: ['Riz', 'Légumes'],
);

const testPage = RestaurantPage(
  items: [testRestaurant],
  page: 1,
  limit: 20,
  total: 1,
);

const cachedPage = RestaurantPage(
  items: [cachedRestaurant],
  page: 1,
  limit: 20,
  total: 1,
);

const testDetail = RestaurantDetail(
  restaurant: testRestaurant,
  categories: [testCategory],
  items: [testItem],
);

const testItemDetail = ItemDetail(item: testItem, restaurant: testRestaurant);

const testFailure = NetworkFailure(message: 'network_error');

/// Repository catalogues piloté par les tests : chaque résultat est injectable,
/// et les appels sont enregistrés pour vérifier pagination / debounce / cache.
class StubCatalogRepository implements CatalogRepository {
  StubCatalogRepository({
    Result<List<Zone>, Failure>? zones,
    RestaurantPage? cache,
    Result<RestaurantPage, Failure>? restaurants,
    Result<List<MenuItem>, Failure>? menuItems,
  }) : zonesResult = zones ?? const Success<List<Zone>, Failure>([testZone]),
       cachedPage = cache,
       restaurantsResult =
           restaurants ?? const Success<RestaurantPage, Failure>(testPage),
       menuResult =
           menuItems ?? const Success<List<MenuItem>, Failure>([testItem]);

  final Result<List<Zone>, Failure> zonesResult;
  final RestaurantPage? cachedPage;
  final Result<RestaurantPage, Failure> restaurantsResult;
  final Result<List<MenuItem>, Failure> menuResult;

  final List<String> restaurantCalls = <String>[];
  int menuCalls = 0;

  @override
  Future<Result<List<Zone>, Failure>> zones() async => zonesResult;

  @override
  Future<RestaurantPage?> cachedRestaurants({
    String? zoneId,
    String? query,
    int page = 1,
    int limit = 20,
  }) async => cachedPage;

  @override
  Future<Result<RestaurantPage, Failure>> restaurants({
    String? zoneId,
    String? query,
    int page = 1,
    int limit = 20,
  }) async {
    restaurantCalls.add('$zoneId|$query|$page|$limit');
    return restaurantsResult;
  }

  @override
  Future<Result<List<MenuItem>, Failure>> menuItems(
    List<String> restaurantIds,
  ) async {
    menuCalls += restaurantIds.length;
    return menuResult;
  }
}

/// Repository restaurant piloté par les tests (fiche et fiche plat).
class StubRestaurantRepository implements RestaurantRepository {
  StubRestaurantRepository({
    Result<RestaurantDetail, Failure>? detail,
    Result<ItemDetail, Failure>? item,
  }) : detailResult =
           detail ?? const Success<RestaurantDetail, Failure>(testDetail),
       itemResult = item ?? const Success<ItemDetail, Failure>(testItemDetail);

  final Result<RestaurantDetail, Failure> detailResult;
  final Result<ItemDetail, Failure> itemResult;

  final List<String> detailCalls = <String>[];
  final List<String> itemCalls = <String>[];

  @override
  Future<Result<RestaurantDetail, Failure>> detail(String restaurantId) async {
    detailCalls.add(restaurantId);
    return detailResult;
  }

  @override
  Future<Result<ItemDetail, Failure>> item(
    String itemId, {
    String? restaurantId,
  }) async {
    itemCalls.add('$itemId|$restaurantId');
    return itemResult;
  }
}
