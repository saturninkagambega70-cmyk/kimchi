import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/features/catalog/presentation/bloc/catalog_bloc.dart';
import 'package:kimchi_client/features/catalog/presentation/bloc/catalog_state.dart';
import 'package:kimchi_client/features/home/presentation/screens/home_screen.dart';

import '../support/app_harness.dart';
import '../support/bloc_fakes.dart';

/// F7 : avec un cache non vide, une panne réseau ou un simple refreshing ne
/// doit pas masquer l'état réel. Les cartes restent affichées, un bandeau
/// discret porte l'information et le retry.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  tearDown(() => I18n.setLocale(const Locale('fr')));

  Future<void> pumpHome(
    WidgetTester tester, {
    required CatalogState state,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final catalog = CatalogBloc(repository: StubCatalogRepository())
      ..emit(state);
    final harness = AppHarness(catalogBloc: catalog);
    harness.registerGlobals();
    await tester.pumpWidget(
      harness.wrap(const MaterialApp(home: Scaffold(body: HomeScreen()))),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('cache non vide + échec réseau : bandeau hors ligne + retry', (
    tester,
  ) async {
    await pumpHome(
      tester,
      state: CatalogState(
        status: CatalogStatus.failure,
        restaurants: [testRestaurant],
        failure: testFailure,
      ),
    );
    expect(find.text(t('client.home.offlineBanner')), findsOneWidget);
    expect(find.text(t('auth.retry')), findsOneWidget);
  });

  testWidgets('cache-then-network : bandeau « actualisation en cours »', (
    tester,
  ) async {
    await pumpHome(
      tester,
      state: CatalogState(
        status: CatalogStatus.content,
        restaurants: [testRestaurant],
        fromCache: true,
      ),
    );
    expect(find.text(t('client.home.cacheBanner')), findsOneWidget);
  });
}
