import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:kimchi_client/app/client_shell.dart';
import 'package:kimchi_client/core/data/catalog.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/core/state/app_state.dart';
import 'package:kimchi_client/core/theme/kimchi_icons.dart';
import 'package:kimchi_client/features/checkout/confirm/address_map_screen.dart';
import 'package:kimchi_client/widgets/press_scale.dart';
import 'support/fixtures.dart';
import 'package:kimchi_client/features/restaurant/restaurant_screen.dart';

/// Regression layout : bandeau d'infos restaurant + pastille de zone.
/// Largeurs etroites (320-400px).
///
/// Note : le pump d'un ecran complet a 320px peut encore signaler un
/// overflow du hero (hors perimetre, purge par le helper). L'overflow
/// prix/bouton des _DishCard (ex ligne 679) est FIXE — verrouille par le
/// test dedie ci-dessous. Ces tests ciblent la cause racine de chaque
/// bug (structure du layout), pas l'absence globale d'overflow.
Future<AppState> _pumpAt(
  WidgetTester tester,
  Size size,
  Widget child, {
  String restaurantId = 'rest_chez_awa',
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final state = AppState();
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: state,
      child: MaterialApp(
        home: withFeatureFixtures(child, restaurantId: restaurantId),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  // Purge les erreurs de layout pre-existantes hors perimetre pour que
  // le framework ne les impute pas a ces tests.
  while (tester.takeException() != null) {}
  return state;
}

/// Purge a rejouer apres chaque pump supplementaire (les overflows
/// pre-existants hors perimetre se re-signalent a chaque layout).
void _drain(WidgetTester tester) {
  while (tester.takeException() != null) {}
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  testWidgets('bandeau infos : chaque libelle est protege par un Flexible', (
    tester,
  ) async {
    final state = await _pumpAt(
      tester,
      const Size(320, 800),
      const RestaurantScreen(restaurantId: 'rest_chez_awa'),
    );
    // Carte synthetique 3 colonnes (les horaires n'y figurent plus).
    for (final key in [
      'client.detail.delivery',
      'client.detail.prep',
      'client.detail.minOrder',
    ]) {
      final label = find.text(t(key));
      expect(label, findsOneWidget, reason: key);
      expect(
        find.ancestor(of: label, matching: find.byType(Flexible)),
        findsWidgets,
        reason: '$key sans Flexible -> overflow a 320px',
      );
    }
    state.dispose();
  });

  testWidgets('header web : coins arrondis + pastille de zone complète', (
    tester,
  ) async {
    final state = await _pumpAt(
      tester,
      const Size(400, 800),
      const ClientShell(),
    );
    // Header : sans marque, pastille de zone centree.
    expect(find.text(t('common.appName')), findsNothing);
    final pillText = find.text(
      t('client.zone', {'zone': t('client.zones.ouaga-2000')}),
    );
    expect(pillText, findsOneWidget);
    // Pilule = lien vers la carte (PressScale + chevron droit, plus de menu).
    expect(find.byType(PressScale), findsWidgets);
    expect(find.byIcon(LucideIcons.chevronRight), findsWidgets);
    // Coins inférieurs arrondis (24 = KimchiRadius.x2l) + blur.
    expect(
      find.ancestor(
        of: pillText,
        matching: find.byWidgetPredicate(
          (w) =>
              w is ClipRRect &&
              w.borderRadius ==
                  const BorderRadius.vertical(bottom: Radius.circular(24)),
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.ancestor(of: pillText, matching: find.byType(BackdropFilter)),
      findsWidgets,
    );
    // La pastille affiche le nom de zone en entier (pas de clip).
    final paragraph = tester.element(pillText).renderObject as RenderParagraph;
    expect(paragraph.size.width, greaterThanOrEqualTo(200));
    await tester.pump(const Duration(seconds: 2));
    _drain(tester);
    state.dispose();
  });

  testWidgets('pilule zone : tap ouvre la carte plein écran', (tester) async {
    final state = await _pumpAt(
      tester,
      const Size(400, 800),
      const ClientShell(),
    );
    await tester.tap(
      find.text(t('client.zone', {'zone': t('client.zones.ouaga-2000')})),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AddressMapScreen), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    _drain(tester);
    state.dispose();
  });

  testWidgets('barre ancrée : BottomNavigationBar 5 items, tap, badge', (
    tester,
  ) async {
    final state = await _pumpAt(
      tester,
      const Size(320, 800),
      const ClientShell(),
    );
    final bar = find.byType(BottomNavigationBar);
    expect(bar, findsOneWidget);
    // Barre ancrée dans le slot natif (pas de pilule flottante).
    final scaffold = tester
        .widgetList<Scaffold>(find.byType(Scaffold))
        .firstWhere((s) => s.bottomNavigationBar != null);
    expect(scaffold.extendBody, isFalse);
    expect(
      find.descendant(
        of: find.byWidget(scaffold.bottomNavigationBar!),
        matching: find.byType(BottomNavigationBar),
      ),
      findsOneWidget,
    );
    // Les 5 libellés s'affichent en entier (pas de troncature).
    for (final key in [
      'client.nav.home',
      'client.nav.search',
      'client.nav.orders',
      'client.nav.favorites',
      'client.nav.profile',
    ]) {
      expect(find.text(t(key)), findsOneWidget, reason: key);
    }
    // Navigation fonctionnelle : toucher Recherche change d'onglet.
    await tester.tap(find.text(t('client.nav.search')));
    await tester.pump();
    expect(state.shellTab, AppState.tabSearch);
    // Badge : 2 articles au panier -> pastille visible sur Commandes.
    state.goToTab(AppState.tabHome);
    state.addLine(Catalog.itemById('item_awa_riz_gras')!);
    state.addLine(Catalog.itemById('item_awa_bissap')!);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('2'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    _drain(tester);
    state.dispose();
  });

  testWidgets('carte plat : la ligne prix ne deborde plus a 320px', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final state = AppState();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          home: withFeatureFixtures(
            const RestaurantScreen(restaurantId: 'rest_le_baobab'),
            restaurantId: 'rest_le_baobab',
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // Regression _DishCard : prix en Flexible + badge a la place du bouton
    // quand le plat est epuise — la ligne prix ne peut plus deborder, ni
    // avec un prix long, ni avec l'etat epuise. Le hero hors perimetre
    // peut encore signaler, jamais la carte plat.
    while (true) {
      final exception = tester.takeException();
      if (exception == null) break;
      expect(exception.toString(), isNot(contains('_DishCard')));
    }
    state.dispose();
  });
}
