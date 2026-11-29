import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/data/catalog.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/core/theme/app_theme.dart';
import 'package:kimchi_client/widgets/add_to_cart_button.dart';
import 'package:kimchi_client/widgets/dish_list_item.dart';

import 'support/app_harness.dart';

/// Régression : le badge « Épuisé » reste lisible (hors opacité 0.6) et aucun
/// bouton d'ajout n'est proposé sur un plat indisponible.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  testWidgets('badge Épuisé contrasté, hors opacité, sans bouton Ajouter', (
    tester,
  ) async {
    final harness = AppHarness();
    harness.registerGlobals();
    final item = Catalog.itemById('item_awa_brochettes')!;
    expect(item.available, isFalse);

    await tester.pumpWidget(
      harness.wrap(
        MaterialApp(
          home: Scaffold(
            body: Center(child: DishListItem(item: item)),
          ),
        ),
        featureFixtures: false,
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text(t('client.item.unavailable')), findsOneWidget);
    expect(
      tester.widget<Text>(find.text(t('client.item.unavailable'))).style?.color,
      KimchiColors.closedChipFg,
    );
    expect(find.byType(AddToCartButton), findsNothing);
    await harness.dispose();
  });
}
