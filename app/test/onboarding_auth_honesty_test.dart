import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/features/onboarding/presentation/screens/onboarding_flow.dart';

import 'support/app_harness.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  testWidgets('connexion onboarding : sous-titre honnête et Google non mort', (
    tester,
  ) async {
    final harness = AppHarness();
    harness.registerGlobals();
    await tester.pumpWidget(
      harness.wrap(const MaterialApp(home: OnboardingFlow())),
    );
    await tester.pump();

    await tester.tap(find.text('Créer un compte'));
    await tester.pumpAndSettle();

    final subtitle = t('client.onboarding.phone.body');
    expect(find.text(subtitle), findsOneWidget);
    expect(subtitle.contains('SMS'), isFalse);
    expect(subtitle.contains('mot de passe'), isTrue);

    // Le bouton Google n'ouvre plus une fausse session :
    final google = find.text(t('common.continueWithGoogle'));
    await tester.ensureVisible(google);
    await tester.tap(google);
    await tester.pump();
    expect(find.text(t('common.googleUnavailable')), findsOneWidget);
    await harness.dispose();
  });
}
