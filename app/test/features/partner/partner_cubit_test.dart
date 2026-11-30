import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/features/partner/domain/entities/partner_request.dart';
import 'package:kimchi_client/features/partner/domain/repositories/partner_repository.dart';
import 'package:kimchi_client/features/partner/presentation/bloc/partner_cubit.dart';

const input = PartnerRequestInput(
  orgName: 'Kagambega SARL',
  restaurantName: 'Le Nouveau Baobab',
  adminName: 'Saturnin',
  email: 'resto@kimchi.test',
);

const request = PartnerRequest(
  id: 'req-1',
  orgName: 'Kagambega SARL',
  restaurantName: 'Le Nouveau Baobab',
  adminName: 'Saturnin',
  email: 'resto@kimchi.test',
  zoneId: 'ouaga-2000',
  status: PartnerRequestStatus.pending,
);

class StubPartnerRepository implements PartnerRepository {
  StubPartnerRepository({this.result, this.mineResult});

  final Result<PartnerRequest, Failure>? result;
  final Result<PartnerRequest?, Failure>? mineResult;
  PartnerRequestInput? submitted;

  @override
  Future<Result<PartnerRequest, Failure>> submit(
    PartnerRequestInput input,
  ) async {
    submitted = input;
    return result ?? const Success<PartnerRequest, Failure>(request);
  }

  @override
  Future<Result<PartnerRequest?, Failure>> mine() async =>
      mineResult ?? const Success<PartnerRequest?, Failure>(null);
}

void main() {
  blocTest<PartnerCubit, PartnerState>(
    'submit : succès — loading puis demande en attente',
    build: () => PartnerCubit(repository: StubPartnerRepository()),
    act: (cubit) => cubit.submit(input),
    expect: () => [
      isA<PartnerState>().having(
        (s) => s.status,
        'status',
        PartnerStatus.loading,
      ),
      isA<PartnerState>()
          .having((s) => s.status, 'status', PartnerStatus.success)
          .having(
            (s) => s.request?.status,
            'status demande',
            PartnerRequestStatus.pending,
          ),
    ],
  );

  blocTest<PartnerCubit, PartnerState>(
    'submit : échec réseau — loading puis failure',
    build: () => PartnerCubit(
      repository: StubPartnerRepository(
        result: const FailureResult<PartnerRequest, Failure>(
          NetworkFailure(message: 'network_error'),
        ),
      ),
    ),
    act: (cubit) => cubit.submit(input),
    expect: () => [
      isA<PartnerState>().having(
        (s) => s.status,
        'status',
        PartnerStatus.loading,
      ),
      isA<PartnerState>()
          .having((s) => s.status, 'status', PartnerStatus.failure)
          .having((s) => s.failure, 'failure', isA<NetworkFailure>()),
    ],
  );

  blocTest<PartnerCubit, PartnerState>(
    'retry : réutilise la dernière saisie après un échec',
    build: () {
      final repository = StubPartnerRepository();
      return PartnerCubit(repository: repository);
    },
    act: (cubit) async {
      await cubit.submit(input);
      await cubit.retry();
    },
    expect: () => [
      isA<PartnerState>().having(
        (s) => s.status,
        'status',
        PartnerStatus.loading,
      ),
      isA<PartnerState>().having(
        (s) => s.status,
        'status',
        PartnerStatus.success,
      ),
      isA<PartnerState>().having(
        (s) => s.status,
        'status',
        PartnerStatus.loading,
      ),
      isA<PartnerState>().having(
        (s) => s.status,
        'status',
        PartnerStatus.success,
      ),
    ],
    verify: (cubit) {
      final repository = cubit.repository as StubPartnerRepository;
      expect(repository.submitted, input);
    },
  );

  blocTest<PartnerCubit, PartnerState>(
    'loadMine : aucune demande → état initial (formulaire visible)',
    build: () => PartnerCubit(repository: StubPartnerRepository()),
    act: (cubit) => cubit.loadMine(),
    expect: () => [
      isA<PartnerState>().having(
        (s) => s.status,
        'status',
        PartnerStatus.loading,
      ),
      isA<PartnerState>().having(
        (s) => s.status,
        'status',
        PartnerStatus.initial,
      ),
    ],
  );

  blocTest<PartnerCubit, PartnerState>(
    'loadMine : demande existante restaurée',
    build: () => PartnerCubit(
      repository: StubPartnerRepository(
        mineResult: const Success<PartnerRequest?, Failure>(request),
      ),
    ),
    act: (cubit) => cubit.loadMine(),
    expect: () => [
      isA<PartnerState>().having(
        (s) => s.status,
        'status',
        PartnerStatus.loading,
      ),
      isA<PartnerState>()
          .having((s) => s.status, 'status', PartnerStatus.success)
          .having((s) => s.request?.id, 'id', 'req-1'),
    ],
  );
}
