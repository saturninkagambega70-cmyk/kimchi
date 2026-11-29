import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/domain/delivery.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/features/account/data/models/address_dto.dart';
import 'package:kimchi_client/features/account/domain/entities/address.dart';
import 'package:kimchi_client/features/checkout/presentation/screens/address_map_screen.dart';

import 'support/app_harness.dart';

/// Page carte + repères (s04, Quartier + Repère) : mapping, repository,
/// sheet, sélection. Les adresses invité vivent désormais dans AccountBloc.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  test('AddressDto : round-trip Mongoose et rejet des documents invalides', () {
    const input = AddressInput(
      label: 'Ouaga 2000',
      line: 'Face à la pharmacie',
      zoneId: 'ouaga-2000',
      lat: 12.37,
      lng: -1.52,
    );
    final body = AddressDto.body(input);
    final address = AddressDto.fromJson({
      ...body,
      '_id': 'addr-1',
      'userId': 'do-not-leak',
    });
    expect(address?.id, 'addr-1');
    expect(address?.line, 'Face à la pharmacie');
    expect(address?.lat, 12.37);
    expect(AddressDto.fromJson({'zoneId': 'x'}), isNull);
    // Une coordonnée invalide est ignorée (jamais de double NaN / cast) :
    // l'adresse reste valide avec lat/lng nuls, et le UI refuse la sélection.
    final invalidCoordinates = AddressDto.fromJson({
      'line': 'y',
      'lat': 'a',
      'lng': 1,
    });
    expect(invalidCoordinates, isNotNull);
    expect(invalidCoordinates!.lat, isNull);
    expect(invalidCoordinates.lng, 1.0);
  });

  test(
    'repository invité : create/update/remove sans doublon fantôme',
    () async {
      final repo = InMemoryAddressRepository();
      const first = AddressInput(
        label: 'Ouaga 2000',
        line: 'Portail rouge',
        zoneId: 'ouaga-2000',
        lat: 12.37,
        lng: -1.52,
      );
      final created = await repo.create(first);
      await repo.create(first);
      final listed = await repo.list();
      expect(listed.valueOrNull, hasLength(2));

      final renamed = Address(
        id: created.valueOrNull?.id,
        label: first.label,
        line: 'Face à la pharmacie',
        zoneId: first.zoneId,
        lat: first.lat,
        lng: first.lng,
      );
      await repo.update(renamed);
      final afterUpdate = await repo.list();
      expect(afterUpdate.valueOrNull, hasLength(2));
      expect(
        afterUpdate.valueOrNull!.any((a) => a.line == 'Face à la pharmacie'),
        isTrue,
      );

      await repo.remove('introuvable');
      expect((await repo.list()).valueOrNull, hasLength(2));
      await repo.remove(created.valueOrNull!.id!);
      expect((await repo.list()).valueOrNull, hasLength(1));
    },
  );

  Future<AppHarness> pumpMap(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final harness = AppHarness();
    harness.registerGlobals();
    await tester.pumpWidget(
      harness.wrap(
        const MaterialApp(home: AddressMapScreen(initialPin: null)),
        featureFixtures: false,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    while (tester.takeException() != null) {}
    return harness;
  }

  testWidgets('sheet : titre zone + vide honnête + bulle quartier', (
    tester,
  ) async {
    final harness = await pumpMap(tester);
    expect(find.text(t('client.address.where_to_deliver')), findsOneWidget);
    expect(
      find.text(
        t('client.address.burkina_delivery_points', {'zone': 'Ouaga 2000'}),
      ),
      findsOneWidget,
    );
    expect(find.text(t('client.location.noSavedAddress')), findsOneWidget);
    // Bulle = quartier courant (pas de rue détectée).
    expect(find.text('Ouaga 2000'), findsWidgets);
    await tester.pump(const Duration(seconds: 2));
    while (tester.takeException() != null) {}
    await harness.dispose();
  });

  testWidgets('sélection repère enregistré -> pop avec ses valeurs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final harness = AppHarness(
      addresses: const [
        Address(
          id: 'addr-1',
          label: 'Ouaga 2000',
          line: 'Portail rouge',
          zoneId: 'ouaga-2000',
          lat: 12.3714,
          lng: -1.5197,
        ),
      ],
    );
    harness.registerGlobals();
    (ZonePoint, String)? result;
    await tester.pumpWidget(
      harness.wrap(
        MaterialApp(
          home: Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () async {
                result = await Navigator.of(ctx).push<(ZonePoint, String)>(
                  MaterialPageRoute(
                    builder: (_) => const AddressMapScreen(initialPin: null),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
        featureFixtures: false,
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Portail rouge'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(result?.$2, 'Portail rouge');
    expect(result?.$1.lat, 12.3714);
    await tester.pump(const Duration(seconds: 2));
    while (tester.takeException() != null) {}
    await harness.dispose();
  });
}
