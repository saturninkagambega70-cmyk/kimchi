import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/features/admin/presentation/bloc/admin_bloc.dart';

import 'fakes.dart';

void main() {
  blocTest<AdminBloc, AdminState>(
    'overview succès : loading puis compteurs',
    build: () => AdminBloc(repository: StubAdminRepository()),
    act: (bloc) => bloc.add(const AdminStarted()),
    expect: () => [
      isA<AdminState>().having(
        (state) => state.status,
        'statut',
        AdminStatus.loading,
      ),
      isA<AdminState>()
          .having((state) => state.status, 'statut', AdminStatus.content)
          .having((state) => state.overview?.restaurants, 'restaurants', 2)
          .having(
            (state) => state.overview?.deliveredRevenueXof,
            'revenu XOF',
            125000,
          ),
    ],
  );

  blocTest<AdminBloc, AdminState>(
    'overview échec : loading puis failure',
    build: () => AdminBloc(
      repository: StubAdminRepository(
        overviewFailure: const NetworkFailure(message: 'offline'),
      ),
    ),
    act: (bloc) => bloc.add(const AdminStarted()),
    expect: () => [
      isA<AdminState>().having(
        (state) => state.status,
        'statut',
        AdminStatus.loading,
      ),
      isA<AdminState>()
          .having((state) => state.status, 'statut', AdminStatus.failure)
          .having((state) => state.failure, 'erreur', isA<NetworkFailure>()),
    ],
  );

  blocTest<AdminBloc, AdminState>(
    'patch restaurant succès : pending puis réponse serveur',
    build: () {
      final repository = StubAdminRepository();
      return AdminBloc(repository: repository);
    },
    seed: () =>
        AdminState(status: AdminStatus.content, overview: testAdminOverview),
    act: (bloc) => bloc.add(
      const AdminRestaurantPatched(
        'rest_1',
        acceptingOrders: false,
        minOrderXof: 2500,
      ),
    ),
    expect: () => [
      isA<AdminState>()
          .having((state) => state.pending, 'en cours', isTrue)
          .having(
            (state) => state.overview?.restaurants,
            'compteurs conservés',
            2,
          ),
      isA<AdminState>()
          .having((state) => state.pending, 'en cours', isFalse)
          .having(
            (state) => state.operation?.acceptingOrders,
            'ouverture',
            isFalse,
          )
          .having(
            (state) => state.operation?.minOrderXof,
            'commande min',
            2500,
          ),
    ],
    verify: (bloc) {
      final repository = bloc.repository as StubAdminRepository;
      expect(repository.patchCalls, 1);
      expect(repository.lastPatchedId, 'rest_1');
      expect(repository.lastAcceptingOrders, isFalse);
      expect(repository.lastMinOrderXof, 2500);
    },
  );

  blocTest<AdminBloc, AdminState>(
    'patch restaurant échec : pending puis failure',
    build: () => AdminBloc(
      repository: StubAdminRepository(
        patchFailure: const ServerFailure(
          'Restaurant introuvable',
          statusCode: 404,
          code: 'not_found',
        ),
      ),
    ),
    seed: () =>
        AdminState(status: AdminStatus.content, overview: testAdminOverview),
    act: (bloc) => bloc.add(
      const AdminRestaurantPatched('rest_1', acceptingOrders: false),
    ),
    expect: () => [
      isA<AdminState>().having((state) => state.pending, 'en cours', isTrue),
      isA<AdminState>()
          .having((state) => state.pending, 'en cours', isFalse)
          .having((state) => state.failure, 'erreur', isA<ServerFailure>())
          .having((state) => state.overview?.users, 'compteurs conservés', 8),
    ],
  );
}
