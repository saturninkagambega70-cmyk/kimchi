import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/features/catalog/domain/entities/catalog_entities.dart';
import 'package:kimchi_client/features/catalog/presentation/bloc/catalog_bloc.dart';
import 'package:kimchi_client/features/catalog/presentation/bloc/catalog_event.dart';
import 'package:kimchi_client/features/catalog/presentation/bloc/catalog_state.dart';

import '../../support/bloc_fakes.dart';

void main() {
  blocTest<CatalogBloc, CatalogState>(
    'CatalogStarted sans cache : loading, zones, puis contenu réseau',
    build: () => CatalogBloc(repository: StubCatalogRepository()),
    act: (bloc) => bloc.add(const CatalogStarted(zoneId: 'ouaga-2000')),
    expect: () => [
      isA<CatalogState>()
          .having((s) => s.status, 'status', CatalogStatus.loading)
          .having((s) => s.restaurants, 'restaurants', isEmpty),
      isA<CatalogState>()
          .having((s) => s.status, 'status', CatalogStatus.loading)
          .having((s) => s.zones, 'zones', [testZone]),
      isA<CatalogState>()
          .having((s) => s.status, 'status', CatalogStatus.content)
          .having((s) => s.restaurants, 'restaurants', [testRestaurant])
          .having((s) => s.items, 'items', [testItem])
          .having((s) => s.fromCache, 'fromCache', isFalse),
    ],
    verify: (bloc) {
      // Pagination envoyée au repository, jamais calculée dans l'UI.
      expect((bloc.repository as StubCatalogRepository).restaurantCalls, [
        'ouaga-2000|null|1|20',
      ]);
    },
  );

  blocTest<CatalogBloc, CatalogState>(
    'CatalogStarted en échec réseau : états loading puis failure avec retry',
    build: () => CatalogBloc(
      repository: StubCatalogRepository(
        restaurants: FailureResult<RestaurantPage, Failure>(testFailure),
      ),
    ),
    act: (bloc) => bloc.add(const CatalogStarted(zoneId: 'ouaga-2000')),
    expect: () => [
      isA<CatalogState>().having(
        (s) => s.status,
        'status',
        CatalogStatus.loading,
      ),
      // Les zones indépendantes restent chargées malgré l'échec restaurants.
      isA<CatalogState>()
          .having((s) => s.status, 'status', CatalogStatus.loading)
          .having((s) => s.zones, 'zones', [testZone]),
      isA<CatalogState>()
          .having((s) => s.status, 'status', CatalogStatus.failure)
          .having((s) => s.failure, 'failure', isA<NetworkFailure>()),
    ],
  );

  blocTest<CatalogBloc, CatalogState>(
    'cache-then-network : cache affiché sans loading, puis réseau (F9)',
    build: () =>
        CatalogBloc(repository: StubCatalogRepository(cache: cachedPage)),
    act: (bloc) => bloc.add(const CatalogStarted(zoneId: 'ouaga-2000')),
    expect: () => [
      isA<CatalogState>()
          .having((s) => s.status, 'status', CatalogStatus.content)
          .having((s) => s.restaurants, 'restaurants', [cachedRestaurant])
          .having((s) => s.fromCache, 'fromCache', isTrue),
      isA<CatalogState>()
          .having((s) => s.status, 'status', CatalogStatus.content)
          .having((s) => s.restaurants, 'restaurants', [cachedRestaurant])
          .having((s) => s.zones, 'zones', [testZone])
          .having((s) => s.fromCache, 'fromCache', isTrue),
      isA<CatalogState>()
          .having((s) => s.status, 'status', CatalogStatus.content)
          .having((s) => s.restaurants, 'restaurants', [testRestaurant])
          .having((s) => s.fromCache, 'fromCache', isFalse),
    ],
    verify: (bloc) {
      expect((bloc.repository as StubCatalogRepository).restaurantCalls, [
        'ouaga-2000|null|1|20',
      ]);
    },
  );

  blocTest<CatalogBloc, CatalogState>(
    'changement de zone : page 1 rechargée pour la nouvelle zone',
    build: () => CatalogBloc(repository: StubCatalogRepository()),
    act: (bloc) => bloc.add(const CatalogZoneSelected('ouaga-2000')),
    expect: () => [
      isA<CatalogState>()
          .having((s) => s.status, 'status', CatalogStatus.loading)
          .having((s) => s.zoneId, 'zoneId', 'ouaga-2000'),
      isA<CatalogState>()
          .having((s) => s.status, 'status', CatalogStatus.loading)
          .having((s) => s.zones, 'zones', [testZone]),
      isA<CatalogState>()
          .having((s) => s.status, 'status', CatalogStatus.content)
          .having((s) => s.zoneId, 'zoneId', 'ouaga-2000'),
    ],
  );
}
