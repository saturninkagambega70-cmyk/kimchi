import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/core/state/app_state.dart';
import 'package:kimchi_client/features/account/account_screen.dart';

/// Profil — hiérarchie refactorée : titres de section h3 (plus légers que
/// h1), préférences (paiement/langue) en tuiles plates sans cercle avec
/// valeur à droite, empty states différenciés (Favoris riche avec cercle,
/// Historique compact + CTA, Adresses compact sans CTA), déconnexion
/// visible seulement si connecté.
Future<AppState> _pumpAccount(
  WidgetTester tester, {
  bool signedIn = false,
}) async {
  tester.view.physicalSize = const Size(360, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final state = AppState();
  if (signedIn) state.signIn('+22670102030', name: 'Awa');
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: state,
      child: const MaterialApp(home: AccountScreen()),
    ),
  );
  await tester.pump();
  return state;
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  testWidgets('invite : empty states différenciés + préférences plates', (
    tester,
  ) async {
    final state = await _pumpAccount(tester);
    expect(tester.takeException(), isNull);

    // Titre de page.
    expect(find.text(t('account.title')), findsOneWidget);
    // Favoris vide : hint riche (carte + cercle + CTA) — le seul.
    expect(find.text(t('account.emptyFavorites')), findsOneWidget);
    // Historique vide : ligne compacte + CTA.
    expect(find.text(t('account.emptyHistory')), findsOneWidget);
    // Adresses vide : ligne compacte sans CTA.
    expect(find.text(t('account.emptyAddresses')), findsOneWidget);
    // Préférences : tuiles label + valeur à droite, sans cercle.
    expect(find.text(t('account.payment')), findsOneWidget);
    expect(find.text(t('account.noPaymentYet')), findsOneWidget);
    expect(find.text(t('account.language')), findsOneWidget);
    expect(find.text(t('account.currentLanguage')), findsOneWidget);
    // Invite : pas de déconnexion.
    expect(find.text(t('account.signOut')), findsNothing);
    state.dispose();
  });

  testWidgets('connecté : déconnexion en ligne plate visible', (tester) async {
    final state = await _pumpAccount(tester, signedIn: true);
    expect(tester.takeException(), isNull);
    expect(find.text(t('account.signOut')), findsOneWidget);
    state.dispose();
  });
}
