import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:kimchi_client/core/domain/delivery.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/core/models/models.dart';
import 'package:kimchi_client/core/state/app_state.dart';
import 'package:kimchi_client/features/checkout/confirm/address_map_screen.dart';

/// Page carte + repères (s04, Quartier + Repère) : store, sheet, sélection.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  test('SavedAddress JSON round-trip + rejets invalides', () {
    final address = SavedAddress(
      zoneId: 'ouaga-2000',
      landmark: 'Face à la pharmacie',
      lat: 12.37,
      lng: -1.52,
    );
    final back = SavedAddress.fromJson(
      Map<String, Object?>.from(address.toJson()),
    );
    expect(back?.landmark, 'Face à la pharmacie');
    expect(SavedAddress.fromJson({'zoneId': 'x'}), isNull);
    expect(
      SavedAddress.fromJson({
        'zoneId': 'x',
        'landmark': 'y',
        'lat': 'a',
        'lng': 1,
      }),
      isNull,
    );
  });

  test('store : ajout sans doublon, réédition bornée, suppression', () async {
    final state = AppState();
    addTearDown(state.dispose);
    const a = SavedAddress(
      zoneId: 'ouaga-2000',
      landmark: 'Portail rouge',
      lat: 12.37,
      lng: -1.52,
    );
    await state.saveAddress(a);
    await state.saveAddress(a);
    expect(state.savedAddresses, hasLength(1));
    await state.renameAddressLandmark(0, '');
    expect(state.savedAddresses.single.landmark, 'Portail rouge');
    await state.renameAddressLandmark(0, 'Face à la pharmacie');
    expect(state.savedAddresses.single.landmark, 'Face à la pharmacie');
    await state.renameAddressLandmark(9, 'x');
    await state.removeAddress(9);
    expect(state.savedAddresses, hasLength(1));
    await state.removeAddress(0);
    expect(state.savedAddresses, isEmpty);
  });

  Future<AppState> pumpMap(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final state = AppState();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: AddressMapScreen(initialPin: null)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    while (tester.takeException() != null) {}
    return state;
  }

  testWidgets('sheet : titre zone + vide honnête + bulle quartier', (
    tester,
  ) async {
    final state = await pumpMap(tester);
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
    state.dispose();
  });

  testWidgets('sélection repère enregistré -> pop avec ses valeurs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final state = AppState();
    await state.saveAddress(
      const SavedAddress(
        zoneId: 'ouaga-2000',
        landmark: 'Portail rouge',
        lat: 12.3714,
        lng: -1.5197,
      ),
    );
    (ZonePoint, String)? result;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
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
    state.dispose();
  });
}
