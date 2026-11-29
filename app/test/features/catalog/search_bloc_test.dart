import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/features/catalog/domain/entities/catalog_entities.dart';
import 'package:kimchi_client/features/catalog/presentation/bloc/search_bloc.dart';
import 'package:kimchi_client/features/catalog/presentation/bloc/search_event.dart';
import 'package:kimchi_client/features/catalog/presentation/bloc/search_state.dart';

import '../../support/bloc_fakes.dart';

void main() {
  blocTest<SearchBloc, SearchState>(
    'recherche vide : loading puis liste de proximité (restaurants + menus)',
    build: () => SearchBloc(repository: StubCatalogRepository()),
    act: (bloc) => bloc.add(const SearchStarted(zoneId: 'ouaga-2000')),
    expect: () => [
      isA<SearchState>()
          .having((s) => s.status, 'status', SearchStatus.loading)
          .having((s) => s.query, 'query', ''),
      isA<SearchState>()
          .having((s) => s.status, 'status', SearchStatus.content)
          .having((s) => s.restaurants, 'restaurants', [testRestaurant])
          .having((s) => s.items, 'items', [testItem]),
    ],
  );

  blocTest<SearchBloc, SearchState>(
    'recherche en échec : failure conservé pour afficher le retry',
    build: () => SearchBloc(
      repository: StubCatalogRepository(
        restaurants: FailureResult<RestaurantPage, Failure>(testFailure),
      ),
    ),
    act: (bloc) => bloc.add(const SearchStarted(zoneId: 'ouaga-2000')),
    expect: () => [
      isA<SearchState>().having(
        (s) => s.status,
        'status',
        SearchStatus.loading,
      ),
      isA<SearchState>()
          .having((s) => s.status, 'status', SearchStatus.failure)
          .having((s) => s.failure, 'failure', isA<NetworkFailure>()),
    ],
  );

  blocTest<SearchBloc, SearchState>(
    'debounce : deux frappes rapides ne déclenchent qu’une requête (la dernière)',
    build: () => SearchBloc(repository: StubCatalogRepository()),
    act: (bloc) {
      bloc.add(const SearchChanged('riz'));
      bloc.add(const SearchChanged('riz gras'));
    },
    wait: const Duration(milliseconds: 350),
    expect: () => [
      isA<SearchState>()
          .having((s) => s.status, 'status', SearchStatus.loading)
          .having((s) => s.query, 'query', 'riz gras'),
      isA<SearchState>()
          .having((s) => s.status, 'status', SearchStatus.content)
          .having((s) => s.query, 'query', 'riz gras'),
    ],
    verify: (bloc) {
      expect((bloc.repository as StubCatalogRepository).restaurantCalls, [
        'ouaga-2000|riz gras|1|50',
      ]);
    },
  );

  blocTest<SearchBloc, SearchState>(
    'sans résultat pour une requête non vide : état empty',
    build: () => SearchBloc(
      repository: StubCatalogRepository(
        restaurants: const Success<RestaurantPage, Failure>(
          RestaurantPage(items: [], page: 1, limit: 50, total: 0),
        ),
      ),
    ),
    act: (bloc) => bloc.add(const SearchChanged('introuvable')),
    wait: const Duration(milliseconds: 350),
    expect: () => [
      isA<SearchState>().having(
        (s) => s.status,
        'status',
        SearchStatus.loading,
      ),
      isA<SearchState>().having((s) => s.status, 'status', SearchStatus.empty),
    ],
  );
}
