import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/features/orders/domain/entities/order.dart';
import 'package:kimchi_client/features/restaurant_space/presentation/bloc/restaurant_space_bloc.dart';

import 'fakes.dart';

void main() {
  blocTest<RestaurantSpaceBloc, RestaurantSpaceState>(
    'démarrage : loading puis file des commandes + réglages',
    build: () => RestaurantSpaceBloc(
      repository: StubRestaurantSpaceRepository(),
      restaurantId: 'rest_1',
    ),
    act: (bloc) => bloc.add(const RestaurantSpaceStarted()),
    expect: () => [
      isA<RestaurantSpaceState>().having(
        (state) => state.status,
        'statut',
        RestaurantSpaceStatus.loading,
      ),
      isA<RestaurantSpaceState>()
          .having(
            (state) => state.status,
            'statut',
            RestaurantSpaceStatus.content,
          )
          .having((state) => state.orders, 'commandes', hasLength(1))
          .having((state) => state.operation?.id, 'restaurant', 'rest_1')
          .having((state) => state.placedCount, 'en attente', 1),
    ],
    verify: (bloc) => expect(
      (bloc.repository as StubRestaurantSpaceRepository).lastOrdersRestaurantId,
      'rest_1',
    ),
  );

  blocTest<RestaurantSpaceBloc, RestaurantSpaceState>(
    'transition acceptée : optimiste puis valeur serveur',
    build: () {
      final repository = StubRestaurantSpaceRepository();
      return RestaurantSpaceBloc(
        repository: repository,
        restaurantId: 'rest_1',
      );
    },
    seed: () => RestaurantSpaceState(
      status: RestaurantSpaceStatus.content,
      orders: [testRestaurantOrder],
      operation: testRestaurantOperation,
    ),
    act: (bloc) =>
        bloc.add(const OrderStatusChanged('order_1', OrderStatus.accepted)),
    expect: () => [
      isA<RestaurantSpaceState>()
          .having(
            (state) => state.orders.single.status,
            'statut optimiste',
            OrderStatus.accepted,
          )
          .having(
            (state) => state.isOrderPending('order_1'),
            'en cours',
            isTrue,
          ),
      isA<RestaurantSpaceState>()
          .having(
            (state) => state.orders.single.status,
            'statut serveur',
            OrderStatus.accepted,
          )
          .having(
            (state) => state.isOrderPending('order_1'),
            'en cours',
            isFalse,
          )
          .having((state) => state.failure, 'erreur', isNull),
    ],
    verify: (bloc) {
      final repository = bloc.repository as StubRestaurantSpaceRepository;
      expect(repository.transitionCalls, 1);
      expect(repository.lastTransitionStatus, OrderStatus.accepted);
    },
  );

  blocTest<RestaurantSpaceBloc, RestaurantSpaceState>(
    'transition refusée : rollback exact et Failure',
    build: () => RestaurantSpaceBloc(
      repository: StubRestaurantSpaceRepository(
        transitionFailure: const ServerFailure(
          'Conflit de statut',
          statusCode: 409,
          code: 'conflict',
        ),
      ),
      restaurantId: 'rest_1',
    ),
    seed: () => RestaurantSpaceState(
      status: RestaurantSpaceStatus.content,
      orders: [testRestaurantOrder],
      operation: testRestaurantOperation,
    ),
    act: (bloc) =>
        bloc.add(const OrderStatusChanged('order_1', OrderStatus.accepted)),
    expect: () => [
      isA<RestaurantSpaceState>().having(
        (state) => state.orders.single.status,
        'statut optimiste',
        OrderStatus.accepted,
      ),
      isA<RestaurantSpaceState>()
          .having(
            (state) => state.orders.single,
            'rollback',
            testRestaurantOrder,
          )
          .having(
            (state) => state.isOrderPending('order_1'),
            'en cours',
            isFalse,
          )
          .having((state) => state.failure, 'erreur', isA<ServerFailure>()),
    ],
  );

  blocTest<RestaurantSpaceBloc, RestaurantSpaceState>(
    'ouverture/fermeture : optimiste puis valeurs serveur',
    build: () => RestaurantSpaceBloc(
      repository: StubRestaurantSpaceRepository(),
      restaurantId: 'rest_1',
    ),
    seed: () => RestaurantSpaceState(
      status: RestaurantSpaceStatus.content,
      orders: [testRestaurantOrder],
      operation: testRestaurantOperation,
    ),
    act: (bloc) => bloc.add(const AcceptingOrdersChanged(false)),
    expect: () => [
      isA<RestaurantSpaceState>()
          .having(
            (state) => state.operation?.acceptingOrders,
            'optimiste',
            isFalse,
          )
          .having((state) => state.pendingAcceptingOrders, 'en cours', isTrue),
      isA<RestaurantSpaceState>()
          .having(
            (state) => state.operation?.acceptingOrders,
            'serveur',
            isFalse,
          )
          .having((state) => state.pendingAcceptingOrders, 'en cours', isFalse),
    ],
  );
}
