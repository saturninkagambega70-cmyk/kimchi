import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/app/item_routes.dart';
import 'package:kimchi_client/app/router.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/core/i18n/locale_cubit.dart';
import 'package:kimchi_client/core/network/token_storage.dart';
import 'package:kimchi_client/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:kimchi_client/features/cart/presentation/bloc/cart_cubit.dart';
import 'package:kimchi_client/features/home/presentation/screens/home_screen.dart';
import 'package:kimchi_client/features/item/presentation/screens/item_screen.dart';
import 'package:kimchi_client/features/onboarding/presentation/bloc/onboarding_cubit.dart';
import 'package:kimchi_client/features/restaurant/presentation/screens/restaurant_screen.dart';
import 'package:kimchi_client/injection.dart';
import 'package:kimchi_client/main.dart' show KimchiApp;
import 'package:kimchi_client/widgets/dish_card.dart';
import 'package:kimchi_client/widgets/restaurant_card.dart';

import '../support/app_harness.dart';
import '../support/fixtures.dart';

/// Régression navigation réelle : les écrans de détail doivent toujours
/// trouver leur bloc de feature, qu'ils soient ouverts par le routeur, par un
/// push local depuis /home ou par le fallback sans go_router.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  setUp(() async {
    await resetDependencies();
    await configureDependencies(
      tokenStorage: InMemoryTokenStorage(),
      catalogRepository: FakeCatalogRepository(),
      restaurantRepository: FakeRestaurantRepository(),
    );
    await sl<OnboardingCubit>().completeOnboarding();
  });

  tearDown(() async => resetDependencies());

  Future<void> pumpHome(WidgetTester tester) async {
    // Surface haute : les cartes du catalogue sont dans la colonne scrollable
    // de /home, on veut un vrai tap dessus plutôt qu'un finder hors écran.
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final auth = sl<AuthBloc>();
    await tester.pumpWidget(
      KimchiApp(
        authBloc: auth,
        cartCubit: sl<CartCubit>(),
        localeCubit: sl<LocaleCubit>(),
        router: createAppRouter(authBloc: auth),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(HomeScreen), findsOneWidget);
  }

  testWidgets('/home → fiche restaurant : RestaurantBloc fourni', (
    tester,
  ) async {
    await pumpHome(tester);
    final card = find.byType(RestaurantCardView).first;
    expect(card, findsWidgets);
    await tester.tap(card);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(RestaurantScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('/home → fiche plat : ItemBloc fourni', (tester) async {
    await pumpHome(tester);
    final dish = find.byType(DishCard).first;
    expect(dish, findsWidgets);
    await tester.tap(dish);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(ItemScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('push local sans go_router : ItemBloc fourni', (tester) async {
    await tester.pumpWidget(
      withAppBlocs(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => openItemPage(context, 'item_awa_riz_gras'),
                  child: const Text('ouvrir le plat'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ouvrir le plat'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(ItemScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
