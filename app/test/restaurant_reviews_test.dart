import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/features/auth/domain/entities/auth_session.dart';
import 'package:kimchi_client/features/restaurant/presentation/screens/restaurant_screen.dart';
import 'package:kimchi_client/features/restaurant/presentation/bloc/review_cubit.dart';

import 'support/app_harness.dart';

/// Sections info fiche restaurant (s17) : avis locaux + gating + affichage.
/// Honnêteté : jamais d'avis seed, invités exclus, téléphone masqué si absent.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  test('ReviewCubit : un avis par compte (réécriture)', () {
    final cubit = ReviewCubit();
    cubit.rate('r1', accountKey: 'user-awa', stars: 5, comment: 'Top');
    cubit.rate('r1', accountKey: 'user-awa', stars: 3, comment: 'Correct');
    final reviews = cubit.state.reviewsOf('r1');
    expect(reviews, hasLength(1));
    expect(reviews.single.stars, 3);
    expect(cubit.state.averageStars('r1'), 3.0);
    expect(cubit.state.averageStars('unknown'), isNull);
    cubit.close();
  });

  test('ReviewCubit : bornes 1-5 et commentaire tronqué à 280', () {
    final cubit = ReviewCubit();
    cubit.rate('r1', accountKey: 'user-awa', stars: 9, comment: 'x' * 400);
    expect(cubit.state.reviewsOf('r1').single.stars, 5);
    expect(cubit.state.reviewsOf('r1').single.comment, hasLength(280));
    cubit.close();
  });

  Future<AppHarness> pumpResto(WidgetTester tester, {AuthUser? user}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final harness = AppHarness(user: user);
    harness.registerGlobals();
    await tester.pumpWidget(
      harness.wrap(
        const MaterialApp(
          home: RestaurantScreen(restaurantId: 'rest_chez_awa'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    while (tester.takeException() != null) {}
    return harness;
  }

  testWidgets('carte intégrée : localisation + avis, téléphone masqué', (
    tester,
  ) async {
    final harness = await pumpResto(tester);
    expect(find.text(t('client.detail.locationSection')), findsOneWidget);
    expect(find.text(t('client.detail.reviewsSection')), findsOneWidget);
    // Seed sans téléphone : section masquée, jamais de numéro inventé.
    expect(find.text(t('client.detail.phoneSection')), findsNothing);
    // Avis repliés : état vide masqué (honnête une fois déplié).
    expect(find.text(t('client.detail.noReviews')), findsNothing);
    await harness.dispose();
  });

  testWidgets('invité : voir les avis mais pas noter', (tester) async {
    final harness = await pumpResto(tester);
    expect(find.text(t('client.detail.signInToRate')), findsNothing);
    await tester.ensureVisible(find.text(t('client.detail.reviewsSection')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('client.detail.reviewsSection')));
    await tester.pump();
    expect(find.text(t('client.detail.signInToRate')), findsOneWidget);
    expect(find.text(t('client.detail.rateCta')), findsNothing);
    await harness.dispose();
  });

  testWidgets('compte : noter met à jour la moyenne', (tester) async {
    final harness = await pumpResto(
      tester,
      user: const AuthUser(
        id: 'user-awa',
        email: 'awa@example.test',
        name: 'Awa',
        phone: '+22670123456',
      ),
    );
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
    expect(harness.reviews.state.averageStars('rest_chez_awa'), 5.0);
    expect(find.textContaining('5,0'), findsWidgets);
    await harness.dispose();
  });
}
