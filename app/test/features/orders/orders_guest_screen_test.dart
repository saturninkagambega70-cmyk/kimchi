import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/features/auth/presentation/screens/login_screen.dart';
import 'package:kimchi_client/features/orders/presentation/screens/orders_screen.dart';
import 'package:kimchi_client/features/orders/presentation/bloc/orders_bloc.dart';

import '../../support/app_harness.dart';

/// Un visiteur non connecté voit un état neutre, jamais une panne serveur.
class _SignInRequiredOrdersBloc extends OrdersBloc {
  _SignInRequiredOrdersBloc()
    : super(
        repository: EmptyOrdersRepository(),
        pollInterval: const Duration(minutes: 10),
      ) {
    emit(const OrdersState(status: OrdersStatus.signInRequired));
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  testWidgets('invité sur /orders : état connexion, aucun message serveur', (
    tester,
  ) async {
    final harness = AppHarness(orders: _SignInRequiredOrdersBloc());
    harness.registerGlobals();
    await tester.pumpWidget(
      harness.wrap(const MaterialApp(home: OrdersScreen())),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text(t('client.orders.signInTitle')), findsOneWidget);
    expect(find.text(t('auth.errors.server')), findsNothing);
    expect((harness.orders.repository as EmptyOrdersRepository), isNotNull);
  });

  testWidgets('CTA invité : ouvre le vrai login avec lien inscription', (
    tester,
  ) async {
    final harness = AppHarness(orders: _SignInRequiredOrdersBloc());
    harness.registerGlobals();
    await tester.pumpWidget(
      harness.wrap(const MaterialApp(home: OrdersScreen())),
    );
    await tester.pump();

    await tester.tap(find.text(t('account.signIn')));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(
      find.text('${t('auth.noAccount')} ${t('auth.switchToRegister')}'),
      findsOneWidget,
    );
    await harness.dispose();
  });
}
