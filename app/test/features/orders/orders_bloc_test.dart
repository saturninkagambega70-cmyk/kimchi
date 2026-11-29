import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/features/orders/presentation/bloc/orders_bloc.dart';

import '../../support/orders_fakes.dart';

void main() {
  blocTest<OrdersBloc, OrdersState>(
    'GET /orders : loading puis contenu avec meta de pagination',
    build: () => OrdersBloc(
      repository: StubOrdersRepository(),
      pollInterval: const Duration(minutes: 10),
    ),
    act: (bloc) => bloc.add(const OrdersStarted(page: 2, limit: 10)),
    expect: () => [
      isA<OrdersState>()
          .having((s) => s.status, 'status', OrdersStatus.loading)
          .having((s) => s.page, 'page', 2),
      isA<OrdersState>()
          .having((s) => s.status, 'status', OrdersStatus.content)
          .having((s) => s.orders, 'orders', hasLength(2))
          .having((s) => s.page, 'page', 2)
          .having((s) => s.total, 'total', 2),
    ],
  );

  blocTest<OrdersBloc, OrdersState>(
    'échec réseau puis retry : loading → failure → loading → content',
    build: () {
      final repo = StubOrdersRepository(
        listFailure: const NetworkFailure(message: 'offline'),
      );
      return OrdersBloc(
        repository: repo,
        pollInterval: const Duration(minutes: 10),
      );
    },
    act: (bloc) async {
      bloc.add(const OrdersStarted());
      // On attend l'échec avant de rendre le stub disponible pour le retry.
      await Future<void>.delayed(const Duration(milliseconds: 10));
      (bloc.repository as StubOrdersRepository).listFailure = null;
      bloc.add(const OrdersRefreshed());
    },
    expect: () => [
      isA<OrdersState>().having(
        (s) => s.status,
        'status',
        OrdersStatus.loading,
      ),
      isA<OrdersState>()
          .having((s) => s.status, 'status', OrdersStatus.failure)
          .having((s) => s.failure, 'failure', isA<NetworkFailure>()),
      isA<OrdersState>().having(
        (s) => s.status,
        'status',
        OrdersStatus.loading,
      ),
      isA<OrdersState>().having(
        (s) => s.status,
        'status',
        OrdersStatus.content,
      ),
    ],
  );

  blocTest<OrdersBloc, OrdersState>(
    'polling : un tick rafraîchit sans écraser la liste affichée',
    build: () => OrdersBloc(
      repository: StubOrdersRepository(),
      pollInterval: const Duration(milliseconds: 15),
    ),
    act: (bloc) => bloc.add(const OrdersStarted()),
    wait: const Duration(milliseconds: 60),
    expect: () => [
      isA<OrdersState>().having(
        (s) => s.status,
        'status',
        OrdersStatus.loading,
      ),
      isA<OrdersState>()
          .having((s) => s.status, 'status', OrdersStatus.content)
          .having((s) => s.orders, 'orders', hasLength(2)),
    ],
    verify: (bloc) => expect(
      (bloc.repository as StubOrdersRepository).listCalls,
      greaterThan(1),
    ),
  );

  blocTest<OrdersBloc, OrdersState>(
    'invité : aucun GET /orders, état signInRequired sans loading',
    build: () => OrdersBloc(
      repository: StubOrdersRepository(),
      pollInterval: const Duration(minutes: 10),
      isAuthenticated: () => false,
    ),
    act: (bloc) => bloc.add(const OrdersStarted()),
    expect: () => [
      isA<OrdersState>().having(
        (s) => s.status,
        'status',
        OrdersStatus.signInRequired,
      ),
    ],
    verify: (bloc) =>
        expect((bloc.repository as StubOrdersRepository).listCalls, 0),
  );

  test(
    '401 : AuthFailure → signInRequired + sync AuthBloc (pas de retry)',
    () async {
      var expiredCallbacks = 0;
      final bloc = OrdersBloc(
        repository: StubOrdersRepository(
          listFailure: const AuthFailure(
            'unauthorized',
            code: 'unauthorized',
            statusCode: 401,
          ),
        ),
        pollInterval: const Duration(minutes: 10),
        onSessionExpired: () => expiredCallbacks++,
      );
      addTearDown(bloc.close);
      final states = <OrdersState>[];
      final sub = bloc.stream.listen(states.add);
      addTearDown(sub.cancel);
      bloc.add(const OrdersStarted());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(states.map((s) => s.status), [
        OrdersStatus.loading,
        OrdersStatus.signInRequired,
      ]);
      expect(states.last.failure, isA<AuthFailure>());
      expect(expiredCallbacks, 1);
    },
  );

  test('close() annule le timer de polling', () async {
    final repo = StubOrdersRepository();
    final bloc = OrdersBloc(
      repository: repo,
      pollInterval: const Duration(milliseconds: 10),
    );
    bloc.add(const OrdersStarted());
    await Future<void>.delayed(const Duration(milliseconds: 40));
    final callsBeforeClose = repo.listCalls;
    await bloc.close();
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(repo.listCalls, callsBeforeClose);
    expect(callsBeforeClose, greaterThan(1));
  });
}
