import 'package:flutter/material.dart';
import 'package:kimchi_client/core/theme/kimchi_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:kimchi_client/core/data/catalog.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/core/models/models.dart';
import 'package:kimchi_client/core/state/app_state.dart';
import 'package:kimchi_client/core/utils/money.dart';
import 'package:kimchi_client/widgets/restaurant_card.dart';

/// RestaurantCardView restructuree — image 100 % pure (aucun overlay),
/// bloc blanc : nom + puce Ouvert/Fermé (sans coeur — le favori se gère
/// depuis la fiche restaurant), temps de preparation, frais.
///
/// Retourne l'AppState : chaque test DOIT appeler `state.dispose()` avant
/// sa fin — le timer periodique de simulation (checkpoints) ne doit pas
/// rester en suspens (meme contrat que layout_overflow_test).
Future<AppState> _pump(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(360, 400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final state = AppState();
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: state,
      child: MaterialApp(
        home: Scaffold(body: Center(child: child)),
      ),
    ),
  );
  await tester.pump();
  return state;
}

RestaurantModel get _restaurant => Catalog.restaurants.first;

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  testWidgets(
    'image pure + bloc blanc : nom, statut reel, temps, frais ; pas d etoile sans donnee',
    (tester) async {
      final state = await _pump(
        tester,
        RestaurantCardView(restaurant: _restaurant),
      );
      expect(tester.takeException(), isNull);

      final openNow = _restaurant.openNow(DateTime.now());
      expect(find.text(_restaurant.name), findsOneWidget);
      expect(
        find.text(t(openNow ? 'client.card.open' : 'client.card.closed')),
        findsOneWidget,
      );
      expect(
        find.text(t('client.card.prep', {'min': _restaurant.prepTimeMin})),
        findsOneWidget,
      );
      final fees =
          '${t('client.card.deliveryFrom')}'
          ' • '
          "${t('client.card.minOrder', {'xof': formatXof(_restaurant.minOrderXof)})}";
      expect(find.text(fees), findsOneWidget);
      // Honnetete : aucune etoile tant qu'aucune note reelle n'existe.
      expect(find.byIcon(LucideIcons.star), findsNothing);
      state.dispose();
    },
  );

  testWidgets('etoile + note des qu une note reelle est fournie', (
    tester,
  ) async {
    final state = await _pump(
      tester,
      RestaurantCardView(restaurant: _restaurant, rating: '4.8'),
    );
    expect(tester.takeException(), isNull);
    expect(find.byIcon(LucideIcons.star), findsOneWidget);
    expect(find.text('4.8'), findsOneWidget);
    state.dispose();
  });

  testWidgets('carte horizontale : tient dans le rail de 250px sans overflow', (
    tester,
  ) async {
    final state = await _pump(
      tester,
      SizedBox(
        height: 250,
        width: 320,
        child: RestaurantCardView(
          restaurant: _restaurant,
          layout: RestaurantCardLayout.horizontal,
        ),
      ),
      size: const Size(400, 320),
    );
    expect(tester.takeException(), isNull);
    state.dispose();
  });
}
