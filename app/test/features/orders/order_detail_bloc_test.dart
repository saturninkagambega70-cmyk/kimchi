import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/features/orders/domain/entities/order.dart';
import 'package:kimchi_client/features/orders/presentation/bloc/order_detail_bloc.dart';

import '../../support/orders_fakes.dart';

void main() {
  blocTest<OrderDetailBloc, OrderDetailState>(
    'GET /orders/:id : chargement puis statut serveur',
    build: () => OrderDetailBloc(
      repository: StubOrdersRepository(),
      pollInterval: const Duration(minutes: 10),
    ),
    act: (bloc) => bloc.add(const OrderDetailOpened('order_1')),
    expect: () => [
      isA<OrderDetailState>().having(
        (s) => s.status,
        'status',
        OrderDetailStatus.loading,
      ),
      isA<OrderDetailState>()
          .having((s) => s.status, 'status', OrderDetailStatus.content)
          .having((s) => s.order?.status, 'statut', OrderStatus.placed),
    ],
  );

  blocTest<OrderDetailBloc, OrderDetailState>(
    '404 : notFound sans commande inventée',
    build: () => OrderDetailBloc(
      repository: StubOrdersRepository(
        detailFailure: const ServerFailure(
          'Commande introuvable',
          statusCode: 404,
          code: 'not_found',
        ),
      ),
      pollInterval: const Duration(minutes: 10),
    ),
    act: (bloc) => bloc.add(const OrderDetailOpened('order_x')),
    expect: () => [
      isA<OrderDetailState>().having(
        (s) => s.status,
        'status',
        OrderDetailStatus.loading,
      ),
      isA<OrderDetailState>()
          .having((s) => s.status, 'status', OrderDetailStatus.failure)
          .having((s) => s.notFound, 'notFound', isTrue),
    ],
  );

  blocTest<OrderDetailBloc, OrderDetailState>(
    'polling : tick sans loading, close annule le timer',
    build: () => OrderDetailBloc(
      repository: StubOrdersRepository(),
      pollInterval: const Duration(milliseconds: 15),
    ),
    act: (bloc) => bloc.add(const OrderDetailOpened('order_1')),
    wait: const Duration(milliseconds: 60),
    expect: () => [
      isA<OrderDetailState>().having(
        (s) => s.status,
        'status',
        OrderDetailStatus.loading,
      ),
      isA<OrderDetailState>().having(
        (s) => s.status,
        'status',
        OrderDetailStatus.content,
      ),
    ],
    verify: (bloc) => expect(
      (bloc.repository as StubOrdersRepository).detailCalls,
      greaterThan(1),
    ),
  );

  blocTest<OrderDetailBloc, OrderDetailState>(
    'annulation : only placed, statut cancelled appliqué',
    build: () => OrderDetailBloc(
      repository: StubOrdersRepository(),
      pollInterval: const Duration(minutes: 10),
    ),
    act: (bloc) async {
      bloc.add(const OrderDetailOpened('order_1'));
      bloc.add(const OrderCancelled(reason: 'Changement de plan'));
    },
    expect: () => [
      isA<OrderDetailState>().having(
        (s) => s.status,
        'status',
        OrderDetailStatus.loading,
      ),
      isA<OrderDetailState>().having(
        (s) => s.status,
        'status',
        OrderDetailStatus.content,
      ),
      isA<OrderDetailState>().having(
        (s) => s.actionStatus,
        'action',
        OrderActionStatus.working,
      ),
      isA<OrderDetailState>()
          .having((s) => s.actionStatus, 'action', OrderActionStatus.success)
          .having((s) => s.order?.status, 'statut', OrderStatus.cancelled),
    ],
    verify: (bloc) =>
        expect((bloc.repository as StubOrdersRepository).cancelCalls, 1),
  );

  blocTest<OrderDetailBloc, OrderDetailState>(
    'annulation refusée si la commande est déjà acceptée',
    build: () => OrderDetailBloc(
      repository: StubOrdersRepository(
        detail: testPlacedOrder.copyWithStatus(OrderStatus.accepted),
      ),
      pollInterval: const Duration(minutes: 10),
    ),
    act: (bloc) async {
      bloc.add(const OrderDetailOpened('order_1'));
      bloc.add(const OrderCancelled());
    },
    expect: () => [
      isA<OrderDetailState>().having(
        (s) => s.status,
        'status',
        OrderDetailStatus.loading,
      ),
      isA<OrderDetailState>().having(
        (s) => s.status,
        'status',
        OrderDetailStatus.content,
      ),
    ],
    verify: (bloc) =>
        expect((bloc.repository as StubOrdersRepository).cancelCalls, 0),
  );

  blocTest<OrderDetailBloc, OrderDetailState>(
    'notation : seulement livrée, score hors bornes rejeté',
    build: () => OrderDetailBloc(
      repository: StubOrdersRepository(detail: testDeliveredOrder),
      pollInterval: const Duration(minutes: 10),
    ),
    act: (bloc) async {
      bloc.add(const OrderDetailOpened('order_2'));
      bloc.add(const OrderRated(score: 5, comment: 'Parfait'));
    },
    expect: () => [
      isA<OrderDetailState>().having(
        (s) => s.status,
        'status',
        OrderDetailStatus.loading,
      ),
      isA<OrderDetailState>().having(
        (s) => s.status,
        'status',
        OrderDetailStatus.content,
      ),
      isA<OrderDetailState>().having(
        (s) => s.actionStatus,
        'action',
        OrderActionStatus.working,
      ),
      isA<OrderDetailState>()
          .having((s) => s.actionStatus, 'action', OrderActionStatus.success)
          .having((s) => s.order?.rating?.score, 'note', 5),
    ],
    verify: (bloc) =>
        expect((bloc.repository as StubOrdersRepository).rateCalls, 1),
  );

  blocTest<OrderDetailBloc, OrderDetailState>(
    'notation refusée si non livrée, score 0 rejeté côté bloc',
    build: () => OrderDetailBloc(
      repository: StubOrdersRepository(),
      pollInterval: const Duration(minutes: 10),
    ),
    act: (bloc) async {
      bloc.add(const OrderDetailOpened('order_1'));
      bloc.add(const OrderRated(score: 0));
    },
    expect: () => [
      isA<OrderDetailState>().having(
        (s) => s.status,
        'status',
        OrderDetailStatus.loading,
      ),
      isA<OrderDetailState>().having(
        (s) => s.status,
        'status',
        OrderDetailStatus.content,
      ),
    ],
    verify: (bloc) =>
        expect((bloc.repository as StubOrdersRepository).rateCalls, 0),
  );

  blocTest<OrderDetailBloc, OrderDetailState>(
    '409 : échec d’action conservé pour retry',
    build: () => OrderDetailBloc(
      repository: StubOrdersRepository(
        cancelFailure: const ServerFailure(
          'Transition non autorisée',
          statusCode: 409,
          code: 'conflict',
        ),
      ),
      pollInterval: const Duration(minutes: 10),
    ),
    act: (bloc) async {
      bloc.add(const OrderDetailOpened('order_1'));
      bloc.add(const OrderCancelled());
    },
    expect: () => [
      isA<OrderDetailState>().having(
        (s) => s.status,
        'status',
        OrderDetailStatus.loading,
      ),
      isA<OrderDetailState>().having(
        (s) => s.status,
        'status',
        OrderDetailStatus.content,
      ),
      isA<OrderDetailState>().having(
        (s) => s.actionStatus,
        'action',
        OrderActionStatus.working,
      ),
      isA<OrderDetailState>()
          .having((s) => s.actionStatus, 'action', OrderActionStatus.failure)
          .having(
            (s) => s.actionFailure,
            'failure',
            isA<ServerFailure>().having((f) => f.statusCode, 'status', 409),
          ),
    ],
  );
}
