import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/domain/delivery.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/features/cart/map_pin_control.dart';
import 'package:kimchi_client/features/checkout/confirm/tile_config.dart';

/// Verification visuelle du livrable carte : la carte se pompe sans crash,
/// l'attribution OSM est affichee, un tap positionne le pin dans la bbox.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  testWidgets('carte OSM : attribution + tap positionne le pin', (tester) async {
    ZonePoint? pin;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 300,
            child: MapPinControl(
              pin: pin,
              onPin: (p) => pin = p,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    // La carte ne plante pas malgre l'absence de reseau en test ; le hint
    // s'affiche tant qu'aucun pin n'est pose.
    expect(find.text(t('client.location.pinHint')), findsOneWidget);
    // L'attribution legale est visible (constante isolee, pas d'URL en dur).
    expect(find.text(TileConfig.attribution), findsOneWidget);
    expect(TileConfig.tileUrlTemplate, contains('tile.openstreetmap.org'));

    // Tap au centre -> pin pose dans la bbox Ouaga.
    await tester.tap(find.byType(MapPinControl));
    await tester.pump();
    expect(pin, isNotNull);
    expect(pin!.lat, inInclusiveRange(12.25, 12.45));
    expect(pin!.lng, inInclusiveRange(-1.62, -1.42));
  });
}
