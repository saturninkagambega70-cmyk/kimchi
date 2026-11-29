import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/features/cart/presentation/cart.dart';
import 'package:kimchi_client/features/checkout/presentation/screens/checkout_flow.dart';
import 'package:kimchi_client/features/orders/presentation/bloc/checkout_bloc.dart';

import 'support/api_json_fakes.dart' as api;
import 'support/app_harness.dart';
import 'support/orders_fakes.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  Future<AppHarness> pumpCheckout(
    WidgetTester tester, {
    required StubOrdersRepository repository,
  }) async {
    final line = CartLine.fromItemSnapshot(
      itemId: api.apiMenuItemId,
      restaurantId: api.apiRestaurantId,
      name: 'Riz gras',
      priceXof: 2500,
    );
    final cart = CartCubit(storage: InMemoryCartStorage([line]));
    await cart.load();
    final harness = AppHarness(
      cart: cart,
      checkout: CheckoutBloc(repository: repository),
    );
    harness.delivery
      ..setAddress('Portail rouge', restaurantIds: cart.state.restaurantIds)
      ..setContactPhone('70123456');
    harness.registerGlobals();
    await tester.pumpWidget(
      harness.wrap(const MaterialApp(home: CheckoutFlow())),
    );
    await tester.pump();
    return harness;
  }

  Future<void> sendPhone(WidgetTester tester) async {
    await tester.enterText(
      find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            w.decoration?.hintText == t('client.checkout.phonePlaceholder'),
      ),
      '70123456',
    );
    await tester.pump();
    await tester.ensureVisible(find.text(t('client.checkout.send')));
    await tester.tap(find.text(t('client.checkout.send')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> payAndConfirm(WidgetTester tester) async {
    final orange = find.text(t('client.checkout.orange')).first;
    await tester.ensureVisible(orange);
    await tester.tap(orange);
    await tester.pump();
    final payCta = find.textContaining(
      t('client.checkout.payCta', {'total': ''}),
    );
    await tester.ensureVisible(payCta);
    await tester.tap(payCta);
    await tester.pump(const Duration(milliseconds: 1400));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'OTP démo : saisie 123456 puis paiement crée la commande et affiche la confirmation',
    (tester) async {
      final repository = StubOrdersRepository();
      final harness = await pumpCheckout(tester, repository: repository);

      await sendPhone(tester);
      expect(find.text(t('client.onboarding.otp.demoHint')), findsOneWidget);
      expect(find.text(t('client.onboarding.otp.demoFill')), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(0), '1');
      await tester.pump();
      await tester.enterText(find.byType(TextField).at(1), '2');
      await tester.pump();
      await tester.enterText(find.byType(TextField).at(2), '3');
      await tester.pump();
      await tester.enterText(find.byType(TextField).at(3), '4');
      await tester.pump();
      await tester.enterText(find.byType(TextField).at(4), '5');
      await tester.pump();
      await tester.enterText(find.byType(TextField).at(5), '6');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(find.text(t('client.checkout.payTitle')), findsOneWidget);
      await payAndConfirm(tester);

      expect(repository.createCalls, 1);
      expect(repository.lastInput?.contactPhone, '+22670123456');
      expect(find.text(t('client.checkout.payConfirmed')), findsOneWidget);
      expect(find.text(t('client.checkout.track')), findsOneWidget);
      await harness.dispose();
    },
  );

  testWidgets(
    'OTP démo : bouton « Remplir le code de test » active la vérification puis confirmation',
    (tester) async {
      final repository = StubOrdersRepository();
      final harness = await pumpCheckout(tester, repository: repository);

      await sendPhone(tester);
      await tester.tap(find.text(t('client.onboarding.otp.demoFill')));
      await tester.pump();
      await tester.tap(find.text(t('client.checkout.verify')));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(find.text(t('client.checkout.payTitle')), findsOneWidget);
      await payAndConfirm(tester);

      expect(repository.createCalls, 1);
      expect(find.text(t('client.checkout.payConfirmed')), findsOneWidget);
      await harness.dispose();
    },
  );
}
