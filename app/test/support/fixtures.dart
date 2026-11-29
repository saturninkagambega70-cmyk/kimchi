import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:kimchi_client/core/data/catalog.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/features/catalog/domain/entities/catalog_entities.dart';
import 'package:kimchi_client/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:kimchi_client/features/catalog/presentation/bloc/catalog_bloc.dart';
import 'package:kimchi_client/features/catalog/presentation/bloc/search_bloc.dart';
import 'package:kimchi_client/features/catalog/presentation/bloc/zone_cubit.dart';
import 'package:kimchi_client/features/restaurant/domain/entities/restaurant_detail.dart';
import 'package:kimchi_client/features/restaurant/domain/repositories/restaurant_repository.dart';
import 'package:kimchi_client/features/restaurant/presentation/bloc/item_bloc.dart';
import 'package:kimchi_client/features/restaurant/presentation/bloc/restaurant_bloc.dart';

/// Repositories en mémoire pour les tests widget : même vocabulaire que
/// l'API, sans Dio ni SharedPreferences.

final _zones = Catalog.zones
    .map(
      (z) => Zone(
        id: z.id,
        name: z.id,
        centerLat: z.lat,
        centerLng: z.lng,
        radiusKm: 5,
      ),
    )
    .toList();

final _restaurants = Catalog.restaurants
    .map(
      (r) => Restaurant(
        id: r.id,
        name: r.name,
        zoneId: r.zoneId,
        address: '',
        phone: r.phoneE164,
        photos: r.photos,
        openHourMinutes: r.openHourMinutes,
        closeHourMinutes: r.closeHourMinutes,
        minOrderXof: r.minOrderXof,
        prepTimeMin: r.prepTimeMin,
        deliveryFeeXof: 500,
        acceptingOrders: true,
        openNow: true,
      ),
    )
    .toList();

final _items = Catalog.items
    .map(
      (i) => MenuItem(
        id: i.id,
        restaurantId: i.restaurantId,
        categoryId: i.categoryId,
        name: i.name,
        description: i.description,
        priceXof: i.priceXof,
        available: i.available,
        photo: i.photoAsset,
        ingredients: i.ingredients ?? const <String>[],
      ),
    )
    .toList();

final _categories = Catalog.categories
    .map(
      (c) => MenuCategory(
        id: c.id,
        restaurantId: c.restaurantId,
        name: c.name,
        sortOrder: 0,
      ),
    )
    .toList();

class FakeCatalogRepository implements CatalogRepository {
  @override
  Future<Result<List<Zone>, Failure>> zones() async =>
      Success<List<Zone>, Failure>(_zones);

  @override
  Future<RestaurantPage?> cachedRestaurants({
    String? zoneId,
    String? query,
    int page = 1,
    int limit = 20,
  }) async => null;

  @override
  Future<Result<RestaurantPage, Failure>> restaurants({
    String? zoneId,
    String? query,
    int page = 1,
    int limit = 20,
  }) async {
    final q = query?.toLowerCase() ?? '';
    final filtered = _restaurants
        .where(
          (r) =>
              (zoneId == null || r.zoneId == zoneId) &&
              (q.isEmpty || r.name.toLowerCase().contains(q)),
        )
        .toList();
    return Success<RestaurantPage, Failure>(
      RestaurantPage(
        items: filtered,
        page: page,
        limit: limit,
        total: filtered.length,
      ),
    );
  }

  @override
  Future<Result<List<MenuItem>, Failure>> menuItems(
    List<String> restaurantIds,
  ) async => Success<List<MenuItem>, Failure>(
    _items.where((i) => restaurantIds.contains(i.restaurantId)).toList(),
  );
}

class FakeRestaurantRepository implements RestaurantRepository {
  @override
  Future<Result<RestaurantDetail, Failure>> detail(String restaurantId) async {
    final restaurant = _restaurants.firstWhere(
      (r) => r.id == restaurantId,
      orElse: () => _restaurants.first,
    );
    return Success<RestaurantDetail, Failure>(
      RestaurantDetail(
        restaurant: restaurant,
        categories: _categories
            .where((c) => c.restaurantId == restaurant.id)
            .toList(),
        items: _items.where((i) => i.restaurantId == restaurant.id).toList(),
      ),
    );
  }

  @override
  Future<Result<ItemDetail, Failure>> item(
    String itemId, {
    String? restaurantId,
  }) async {
    final item = _items.firstWhere((i) => i.id == itemId);
    final owner = _restaurants.firstWhere((r) => r.id == item.restaurantId);
    return Success<ItemDetail, Failure>(
      ItemDetail(item: item, restaurant: owner),
    );
  }
}

/// Fournit tous les blocs utilisés par les écrans migrateés. Les tests qui
/// ne ciblent qu'un écran restent ainsi montés avec leur MaterialApp historique.
Widget withFeatureFixtures(
  Widget child, {
  String restaurantId = 'rest_chez_awa',
}) {
  return MultiBlocProvider(
    providers: [
      BlocProvider<CatalogBloc>(
        create: (_) => CatalogBloc(repository: FakeCatalogRepository()),
      ),
      BlocProvider<SearchBloc>(
        create: (_) => SearchBloc(repository: FakeCatalogRepository()),
      ),
      BlocProvider<ZoneCubit>(
        create: (_) => ZoneCubit(repository: FakeCatalogRepository()),
      ),
      BlocProvider<RestaurantBloc>(
        create: (_) =>
            RestaurantBloc(repository: FakeRestaurantRepository())
              ..add(RestaurantOpened(restaurantId)),
      ),
      BlocProvider<ItemBloc>(
        create: (_) => ItemBloc(repository: FakeRestaurantRepository()),
      ),
    ],
    child: child,
  );
}
