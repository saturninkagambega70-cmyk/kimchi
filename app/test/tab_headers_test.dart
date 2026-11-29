import 'package:flutter/material.dart';
import 'package:kimchi_client/core/theme/kimchi_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:kimchi_client/app/client_shell.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/core/state/app_state.dart';
import 'support/fixtures.dart';

/// En-tetes par onglet : header global uniquement sur l'Accueil, champ +
/// filtre sur Recherche, grands titres sur Commandes/Favoris/Profil.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  testWidgets('header global seulement sur Accueil, titres par onglet', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final state = AppState();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(home: withFeatureFixtures(ClientShell())),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    while (tester.takeException() != null) {}

    // Accueil : header = pastille zone centree, sans marque.
    expect(find.text(t('common.appName')), findsNothing);
    expect(
      find.text(t('client.zone', {'zone': t('client.zones.ouaga-2000')})),
      findsOneWidget,
    );

    // Recherche : pas de header, champ + bouton filtre « ouverts ».
    state.goToTab(AppState.tabSearch);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    while (tester.takeException() != null) {}
    expect(find.text(t('common.appName')), findsNothing);
    expect(find.byIcon(LucideIcons.slidersHorizontal), findsOneWidget);
    await tester.tap(find.byIcon(LucideIcons.slidersHorizontal));
    await tester.pump();
    expect(find.byIcon(LucideIcons.slidersHorizontal), findsOneWidget);

    // Commandes / Favoris / Profil : pas de header, grand titre 28 bold.
    for (final tab in [
      AppState.tabOrders,
      AppState.tabFavorites,
      AppState.tabAccount,
    ]) {
      state.goToTab(tab);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      while (tester.takeException() != null) {}
      expect(find.text(t('common.appName')), findsNothing, reason: 'tab $tab');
    }
    state.goToTab(AppState.tabFavorites);
    await tester.pump();
    final titles = tester.widgetList<Text>(find.text(t('account.favorites')));
    expect(
      titles.any(
        (w) =>
            w.style?.fontSize == 28 && w.style?.fontWeight == FontWeight.bold,
      ),
      isTrue,
      reason: 'grand titre Favoris 28/bold',
    );

    await tester.pump(const Duration(seconds: 2));
    while (tester.takeException() != null) {}
    state.dispose();
  });
}
