import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/features/restaurant/domain/entities/restaurant_detail.dart';
import 'package:kimchi_client/features/restaurant/presentation/bloc/item_bloc.dart';

import '../../support/bloc_fakes.dart';

void main() {
  blocTest<ItemBloc, ItemState>(
    'fiche plat : item + restaurant récupérés en une seule fiche',
    build: () => ItemBloc(repository: StubRestaurantRepository()),
    act: (bloc) => bloc.add(
      const ItemOpened('item_awa_riz', restaurantId: 'rest_chez_awa'),
    ),
    expect: () => [
      isA<ItemState>().having((s) => s.status, 'status', ItemStatus.loading),
      isA<ItemState>()
          .having((s) => s.status, 'status', ItemStatus.content)
          .having((s) => s.detail, 'detail', testItemDetail),
    ],
    verify: (bloc) {
      expect((bloc.repository as StubRestaurantRepository).itemCalls, [
        'item_awa_riz|rest_chez_awa',
      ]);
    },
  );

  blocTest<ItemBloc, ItemState>(
    'fiche plat en échec : failure explicite pour le retry',
    build: () => ItemBloc(
      repository: StubRestaurantRepository(
        item: FailureResult<ItemDetail, Failure>(testFailure),
      ),
    ),
    act: (bloc) => bloc.add(const ItemOpened('item_awa_riz')),
    expect: () => [
      isA<ItemState>().having((s) => s.status, 'status', ItemStatus.loading),
      isA<ItemState>()
          .having((s) => s.status, 'status', ItemStatus.failure)
          .having((s) => s.failure, 'failure', isA<NetworkFailure>()),
    ],
  );
}
