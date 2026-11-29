import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/features/restaurant/domain/entities/restaurant_detail.dart';
import 'package:kimchi_client/features/restaurant/presentation/bloc/restaurant_bloc.dart';

import '../../support/bloc_fakes.dart';

void main() {
  blocTest<RestaurantBloc, RestaurantState>(
    'fiche restaurant : GET /restaurants/:id puis première catégorie active',
    build: () => RestaurantBloc(repository: StubRestaurantRepository()),
    act: (bloc) => bloc.add(const RestaurantOpened('rest_chez_awa')),
    expect: () => [
      isA<RestaurantState>().having(
        (s) => s.status,
        'status',
        RestaurantStatus.loading,
      ),
      isA<RestaurantState>()
          .having((s) => s.status, 'status', RestaurantStatus.content)
          .having((s) => s.detail, 'detail', testDetail)
          .having((s) => s.activeCategoryId, 'activeCategoryId', 'cat_plats'),
    ],
    verify: (bloc) {
      expect((bloc.repository as StubRestaurantRepository).detailCalls, [
        'rest_chez_awa',
      ]);
    },
  );

  blocTest<RestaurantBloc, RestaurantState>(
    'fiche restaurant en échec : failure explicite (retry possible)',
    build: () => RestaurantBloc(
      repository: StubRestaurantRepository(
        detail: FailureResult<RestaurantDetail, Failure>(testFailure),
      ),
    ),
    act: (bloc) => bloc.add(const RestaurantOpened('rest_chez_awa')),
    expect: () => [
      isA<RestaurantState>().having(
        (s) => s.status,
        'status',
        RestaurantStatus.loading,
      ),
      isA<RestaurantState>()
          .having((s) => s.status, 'status', RestaurantStatus.failure)
          .having((s) => s.failure, 'failure', isA<NetworkFailure>()),
    ],
  );

  blocTest<RestaurantBloc, RestaurantState>(
    'sélection de catégorie : state local sans nouvelle requête réseau',
    build: () => RestaurantBloc(repository: StubRestaurantRepository()),
    seed: () =>
        RestaurantState(status: RestaurantStatus.content, detail: testDetail),
    act: (bloc) => bloc.add(const MenuCategorySelected('cat_boissons')),
    expect: () => [
      isA<RestaurantState>().having(
        (s) => s.activeCategoryId,
        'activeCategoryId',
        'cat_boissons',
      ),
    ],
    verify: (bloc) {
      expect(
        (bloc.repository as StubRestaurantRepository).detailCalls,
        isEmpty,
      );
    },
  );
}
