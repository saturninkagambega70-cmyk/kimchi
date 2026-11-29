import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/app/router.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/core/i18n/locale_cubit.dart';
import 'package:kimchi_client/core/network/token_storage.dart';
import 'package:kimchi_client/core/utils/money.dart';
import 'package:kimchi_client/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:kimchi_client/features/cart/presentation/cart.dart';
import 'package:kimchi_client/features/cart/presentation/widgets/cart_editor.dart';
import 'package:kimchi_client/features/catalog/domain/entities/catalog_entities.dart';
import 'package:kimchi_client/features/checkout/presentation/screens/confirm_tunnel.dart';
import 'package:kimchi_client/features/onboarding/presentation/bloc/onboarding_cubit.dart';
import 'package:kimchi_client/features/orders/presentation/screens/orders_screen.dart';
import 'package:kimchi_client/injection.dart';
import 'package:kimchi_client/main.dart' show KimchiApp;

import '../support/api_json_fakes.dart';
import '../support/app_harness.dart' show EmptyOrdersRepository, withAppBlocs;
import '../support/bloc_fakes.dart';
import '../support/fixtures.dart' show FakeRestaurantRepository;

/// Régression : CatalogBloc est fourni une seule fois à la racine, donc
/// accessible depuis /orders (et depuis les routes takeover) avec un panier
/// dont les IDs viennent de l'API. Les écrans restent aussi montables seuls,
/// sans ce provider, dans les tests widget isolés.
void main() {
  CartLine apiCartLine() => CartLine(
    itemId: apiMenuItemId,
    restaurantId: apiRestaurantId,
    name: 'Riz gras',
    priceXof: 1500,
    quantity: 1,
    photo: 'assets/photos/riz-gras.jpg',
  );

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  setUp(() async {
    await resetDependencies();
    await configureDependencies(
      tokenStorage: InMemoryTokenStorage(),
      catalogRepository: StubCatalogRepository(
        zones: Success<List<Zone>, Failure>([apiZoneEntity()]),
        restaurants: Success<RestaurantPage, Failure>(
          RestaurantPage(
            items: [apiRestaurantEntity()],
            page: 1,
            limit: 20,
            total: 1,
          ),
        ),
        menuItems: Success<List<MenuItem>, Failure>([apiMenuItemEntity()]),
      ),
      restaurantRepository: FakeRestaurantRepository(),
      ordersRepository: EmptyOrdersRepository(),
      cartStorage: InMemoryCartStorage([apiCartLine()]),
    );
    await sl<CartCubit>().load();
    await sl<OnboardingCubit>().completeOnboarding();
  });

  tearDown(() async => resetDependencies());

  testWidgets('vrai GoRouter : /orders avec un plat API ne lève pas de '
      'ProviderNotFoundException', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final auth = sl<AuthBloc>();
    final router = createAppRouter(authBloc: auth);
    await tester.pumpWidget(
      KimchiApp(
        authBloc: auth,
        cartCubit: sl<CartCubit>(),
        localeCubit: sl<LocaleCubit>(),
        router: router,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    router.go('/orders');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(OrdersScreen), findsOneWidget);
    expect(find.byType(CartLinesEditor), findsOneWidget);
    // ObjectId résolu depuis le catalogue API : ni prix zéro ni nom inventé.
    expect(find.text('Chez Awa'), findsWidgets);
    expect(find.text(formatXof(1500)), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('OrdersScreen isolé sans CatalogBloc : aucun crash', (
    tester,
  ) async {
    final cart = CartCubit(storage: InMemoryCartStorage([apiCartLine()]));
    await cart.load();
    await tester.pumpWidget(
      withAppBlocs(
        MaterialApp(home: OrdersScreen()),
        cart: cart,
        featureFixtures: false,
      ),
    );
    await tester.pump();

    expect(find.byType(CartLinesEditor), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ConfirmTunnel/InfoStep isolé sans CatalogBloc : aucun crash', (
    tester,
  ) async {
    final cart = CartCubit(storage: InMemoryCartStorage([apiCartLine()]));
    await cart.load();
    await tester.pumpWidget(
      withAppBlocs(
        MaterialApp(home: const ConfirmTunnel()),
        cart: cart,
        featureFixtures: false,
      ),
    );
    await tester.pump();

    expect(find.text(t('client.confirm.title')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
