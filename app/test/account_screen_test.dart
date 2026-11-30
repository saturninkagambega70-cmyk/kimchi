import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/features/account/presentation/bloc/account_state.dart';
import 'package:kimchi_client/features/account/presentation/screens/account_screen.dart';
import 'package:kimchi_client/features/auth/domain/entities/auth_session.dart';
import 'package:kimchi_client/features/auth/presentation/screens/login_screen.dart';
import 'package:kimchi_client/features/auth/presentation/screens/register_screen.dart';

import 'support/app_harness.dart';

/// Profil — hiérarchie refactorée : titres de section h3 (plus légers que
/// h1), préférences (paiement/langue) en tuiles plates sans cercle avec
/// valeur à droite, empty states différenciés (Favoris riche avec cercle,
/// Historique compact + CTA, Adresses compact sans CTA), déconnexion
/// visible seulement si connecté.
Future<AppHarness> _pumpAccount(
  WidgetTester tester, {
  bool signedIn = false,
}) async {
  tester.view.physicalSize = const Size(360, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final harness = AppHarness(
    user: signedIn
        ? const AuthUser(
            id: 'user-awa',
            email: 'awa@example.test',
            name: 'Awa',
            phone: '+22670102030',
          )
        : null,
  );
  harness.registerGlobals();
  await tester.pumpWidget(
    harness.wrap(
      const MaterialApp(home: AccountScreen()),
      featureFixtures: false,
    ),
  );
  await tester.pump();
  return harness;
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  tearDown(() => I18n.setLocale(const Locale('fr')));

  testWidgets('invite : empty states différenciés + préférences plates', (
    tester,
  ) async {
    final harness = await _pumpAccount(tester);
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
    await harness.dispose();
  });

  testWidgets('invite : « Se connecter » ouvre le login, puis inscription', (
    tester,
  ) async {
    final harness = await _pumpAccount(tester);
    await tester.tap(find.text(t('account.signIn')).first);
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    final registerLink = find.text(
      '${t('auth.noAccount')} ${t('auth.switchToRegister')}',
    );
    expect(registerLink, findsOneWidget);

    await tester.tap(registerLink);
    await tester.pumpAndSettle();
    expect(find.byType(RegisterScreen), findsOneWidget);
    await harness.dispose();
  });

  testWidgets('connecté : déconnexion en ligne plate visible', (tester) async {
    final harness = await _pumpAccount(tester, signedIn: true);
    expect(tester.takeException(), isNull);
    expect(find.text(t('account.signOut')), findsOneWidget);
    await harness.dispose();
  });

  testWidgets('échec du profil : bandeau erreur + retry (F7)', (tester) async {
    final harness = await _pumpAccount(tester, signedIn: true);
    await tester.pumpAndSettle();
    harness.account.emit(
      AccountState(
        status: AccountStatus.failure,
        user: harness.auth.state.user,
        failure: const NetworkFailure(message: 'network_error'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(t('auth.errors.server')), findsOneWidget);
    expect(find.text(t('auth.retry')), findsOneWidget);
    await tester.tap(find.text(t('auth.retry')));
    await tester.pumpAndSettle();
    expect(find.text(t('auth.errors.server')), findsNothing);
    await harness.dispose();
  });

  testWidgets('langue : le selecteur bascule FR → EN en direct', (
    tester,
  ) async {
    final harness = await _pumpAccount(tester);
    expect(find.text('Français'), findsOneWidget);

    await tester.tap(find.text(t('account.language')));
    await tester.pumpAndSettle();
    expect(find.text(t('account.languagePickerTitle')), findsOneWidget);

    await tester.tap(find.text(t('account.languageEnglish')));
    await tester.pumpAndSettle();

    expect(find.text('English'), findsWidgets);
    expect(t('account.title'), 'Profile');
    expect(harness.locale.state.languageCode, 'en');
    await harness.dispose();
  });
}
