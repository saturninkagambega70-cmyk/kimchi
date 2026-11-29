import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/core/state/app_state.dart';
import 'package:kimchi_client/features/restaurant/restaurant_screen.dart';
import 'support/fixtures.dart';

/// Sections info fiche restaurant (s17) : store avis + gating + affichage.
/// Honnêteté : jamais d'avis seed, invités exclus, téléphone masqué si absent.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  test('rateRestaurant : no-op si invité, un avis par compte (réécriture)', () {
    final state = AppState();
    state.rateRestaurant('r1', stars: 5, comment: 'Top');
    expect(state.reviewsOf('r1'), isEmpty);

    state.signIn('+22670123456');
    state.rateRestaurant('r1', stars: 5, comment: 'Top');
    state.rateRestaurant('r1', stars: 3, comment: 'Correct');
    final reviews = state.reviewsOf('r1');
    expect(reviews, hasLength(1));
    expect(reviews.single.stars, 3);
    expect(state.averageStars('r1'), 3.0);
    expect(state.averageStars('unknown'), isNull);
    state.dispose();
  });

  test('rateRestaurant : bornes 1-5 et commentaire tronqué à 280', () {
    final state = AppState();
    state.signIn('+22670123456');
    state.rateRestaurant('r1', stars: 9, comment: 'x' * 400);
    expect(state.reviewsOf('r1').single.stars, 5);
    expect(state.reviewsOf('r1').single.comment, hasLength(280));
    state.dispose();
  });

  Future<AppState> pumpResto(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final state = AppState();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: MaterialApp(
          home: withFeatureFixtures(
            const RestaurantScreen(restaurantId: 'rest_chez_awa'),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    while (tester.takeException() != null) {}
    return state;
  }

  testWidgets('carte intégrée : localisation + avis, téléphone masqué', (
    tester,
  ) async {
    final state = await pumpResto(tester);
    expect(find.text(t('client.detail.locationSection')), findsOneWidget);
    expect(find.text(t('client.detail.reviewsSection')), findsOneWidget);
    // Seed sans téléphone : section masquée, jamais de numéro inventé.
    expect(find.text(t('client.detail.phoneSection')), findsNothing);
    // Avis repliés : état vide masqué (honnête une fois déplié).
    expect(find.text(t('client.detail.noReviews')), findsNothing);
    state.dispose();
  });

  testWidgets('invité : voir les avis mais pas noter', (tester) async {
    final state = await pumpResto(tester);
    expect(find.text(t('client.detail.signInToRate')), findsNothing);
    await tester.ensureVisible(find.text(t('client.detail.reviewsSection')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('client.detail.reviewsSection')));
    await tester.pump();
    expect(find.text(t('client.detail.signInToRate')), findsOneWidget);
    expect(find.text(t('client.detail.rateCta')), findsNothing);
    state.dispose();
  });

  testWidgets('compte : noter met à jour la moyenne', (tester) async {
    final state = await pumpResto(tester);
    state.signIn('+22670123456');
    await tester.pump();
    await tester.ensureVisible(find.text(t('client.detail.reviewsSection')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('client.detail.reviewsSection')));
    await tester.pump();
    await tester.tap(find.text(t('client.detail.rateCta')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(t('client.detail.rateTitle')), findsOneWidget);
    await tester.tap(find.text(t('client.detail.rateSubmit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(state.averageStars('rest_chez_awa'), 5.0);
    expect(find.textContaining('5,0'), findsWidgets);
    state.dispose();
  });
}
