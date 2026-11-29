import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/features/catalog/domain/entities/catalog_entities.dart';
import 'package:kimchi_client/features/catalog/presentation/bloc/zone_cubit.dart';

import '../../support/bloc_fakes.dart';

/// `ZoneCubit` expose la liste chargeable des zones : le choix effectif de la
/// zone est fait par `OnboardingCubit.selectZone` (voir son bloc_test). Ici on
/// couvre le chargement, le rechargement et les cas limites de cette liste.
void main() {
  test('état initial : aucune zone chargée, pas de failure', () {
    final cubit = ZoneCubit(repository: StubCatalogRepository());
    addTearDown(cubit.close);

    expect(cubit.state.status, ZoneStatus.initial);
    expect(cubit.state.zones, isEmpty);
    expect(cubit.state.failure, isNull);
  });

  blocTest<ZoneCubit, ZoneState>(
    'load : loading puis contenu avec les zones disponibles à la sélection',
    build: () => ZoneCubit(
      repository: StubCatalogRepository(
        zones: Success<List<Zone>, Failure>([
          testZone,
          const Zone(
            id: 'centre-ville',
            name: 'Centre-ville',
            centerLat: 12.37,
            centerLng: -1.53,
            radiusKm: 4,
          ),
        ]),
      ),
    ),
    act: (cubit) => cubit.load(),
    expect: () => [
      isA<ZoneState>()
          .having((s) => s.status, 'status', ZoneStatus.loading)
          .having((s) => s.zones, 'zones', isEmpty),
      isA<ZoneState>()
          .having((s) => s.status, 'status', ZoneStatus.content)
          .having((s) => s.zones.map((z) => z.id), 'ids', [
            'ouaga-2000',
            'centre-ville',
          ])
          .having((s) => s.failure, 'failure', isNull),
    ],
  );

  blocTest<ZoneCubit, ZoneState>(
    'load en échec : loading puis failure explicite pour le retry',
    build: () => ZoneCubit(
      repository: StubCatalogRepository(
        zones: FailureResult<List<Zone>, Failure>(testFailure),
      ),
    ),
    act: (cubit) => cubit.load(),
    expect: () => [
      isA<ZoneState>().having((s) => s.status, 'status', ZoneStatus.loading),
      isA<ZoneState>()
          .having((s) => s.status, 'status', ZoneStatus.failure)
          .having((s) => s.failure, 'failure', isA<NetworkFailure>())
          .having((s) => s.zones, 'zones', isEmpty),
    ],
  );

  blocTest<ZoneCubit, ZoneState>(
    'load : liste vide = contenu valide, pas un échec',
    build: () => ZoneCubit(
      repository: StubCatalogRepository(
        zones: const Success<List<Zone>, Failure>([]),
      ),
    ),
    act: (cubit) => cubit.load(),
    expect: () => [
      isA<ZoneState>().having((s) => s.status, 'status', ZoneStatus.loading),
      isA<ZoneState>()
          .having((s) => s.status, 'status', ZoneStatus.content)
          .having((s) => s.zones, 'zones', isEmpty)
          .having((s) => s.failure, 'failure', isNull),
    ],
  );

  blocTest<ZoneCubit, ZoneState>(
    'rechargement : repasse par loading avant de remplacer les zones',
    build: () => ZoneCubit(repository: StubCatalogRepository()),
    act: (cubit) async {
      await cubit.load();
      await cubit.load();
    },
    expect: () => [
      isA<ZoneState>().having(
        (s) => s.status,
        'premier loading',
        ZoneStatus.loading,
      ),
      isA<ZoneState>()
          .having((s) => s.status, 'premier contenu', ZoneStatus.content)
          .having((s) => s.zones, 'zones', [testZone]),
      isA<ZoneState>().having(
        (s) => s.status,
        'second loading',
        ZoneStatus.loading,
      ),
      isA<ZoneState>()
          .having((s) => s.status, 'second contenu', ZoneStatus.content)
          .having((s) => s.zones, 'zones', [testZone]),
    ],
  );
}
