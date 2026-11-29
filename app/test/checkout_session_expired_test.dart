import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/features/auth/domain/entities/auth_session.dart';
import 'package:kimchi_client/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:kimchi_client/features/auth/presentation/bloc/auth_state.dart';
import 'package:kimchi_client/features/auth/presentation/screens/login_screen.dart';
import 'package:kimchi_client/features/auth/presentation/widgets/auth_actions.dart';
import 'package:kimchi_client/features/cart/presentation/cart.dart';
import 'package:kimchi_client/features/checkout/presentation/screens/checkout_flow.dart';
import 'package:kimchi_client/features/orders/presentation/bloc/checkout_bloc.dart';

import 'support/api_json_fakes.dart' as api;
import 'support/app_harness.dart';
import 'support/orders_fakes.dart';

/// Régression : un 401 pendant le paiement doit ouvrir le vrai LoginScreen
/// (même quand CheckoutFlow est un takeover Navigator), revenir au paiement
/// avec le panier intact, et n'afficher qu'une fois « Session expirée ».
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  const user = AuthUser(
    id: 'user_1',
    email: 'awa@example.com',
    name: 'Awa',
    role: AuthRole.customer,
  );

  testWidgets(
    '401 au paiement : session réinitialisée, login puis retour au panier',
    (tester) async {
      final line = CartLine.fromItemSnapshot(
        itemId: api.apiMenuItemId,
        restaurantId: api.apiRestaurantId,
        name: 'Riz gras',
        priceXof: 2500,
      );
      final cart = CartCubit(storage: InMemoryCartStorage([line]));
      await cart.load();
      final repository = StubOrdersRepository(
        createFailure: const AuthFailure('Session expirée côté API'),
      );
      final auth =
          AuthBloc(
            authRepository: FakeAuthRepository(
              AuthSession(
                user: user,
                tokens: const AuthTokens(
                  accessToken: 'expired',
                  refreshToken: 'expired',
                ),
              ),
            ),
          )..emit(
            AuthState.authenticated(
              const AuthSession(
                user: user,
                tokens: AuthTokens(
                  accessToken: 'expired',
                  refreshToken: 'expired',
                ),
              ),
            ),
          );
      addTearDown(auth.close);
      final harness = AppHarness(
        auth: auth,
        cart: cart,
        checkout: CheckoutBloc(repository: repository),
      );
      harness.delivery
        ..setAddress('Portail rouge', restaurantIds: cart.state.restaurantIds)
        ..setContactPhone('70123456');
      harness.registerGlobals();

      await tester.pumpWidget(harness.wrap(MaterialApp(home: CheckoutFlow())));
      await tester.pump();
      // Session valide au départ : la porte identité est déjà franchie.
      expect(find.text(t('client.checkout.payTitle')), findsOneWidget);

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

      expect(repository.createCalls, 1);
      expect(find.text(t('client.checkout.payFailed')), findsOneWidget);
      // Le texte n'est affiché qu'une fois (ancien doublon supprimé).
      expect(
        find.textContaining(t('auth.errors.sessionExpired')),
        findsOneWidget,
      );
      // L'AuthBloc est passé en invité dès le 401, avant même le clic.
      expect(auth.state.isGuest, isTrue);

      await tester.tap(find.text(t('account.signIn')));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(0), user.email);
      await tester.enterText(find.byType(TextField).at(1), 'secret123');
      await tester.ensureVisible(find.byType(AuthSubmitButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(AuthSubmitButton));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 100));

      // Retour automatique sur l'écran de paiement, panier intact.
      expect(find.byType(LoginScreen), findsNothing);
      expect(find.text(t('client.checkout.payTitle')), findsOneWidget);
      expect(find.text(t('client.checkout.payFailed')), findsNothing);
      expect(cart.state.lines, hasLength(1));
      expect(auth.state.isAuthenticated, isTrue);
      await harness.dispose();
    },
  );
}
