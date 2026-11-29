import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/core/utils/money.dart';
import 'package:kimchi_client/features/cart/presentation/cart.dart';
import 'package:kimchi_client/features/catalog/domain/entities/catalog_entities.dart';
import 'package:kimchi_client/features/catalog/presentation/bloc/catalog_bloc.dart';
import 'package:kimchi_client/features/catalog/presentation/bloc/catalog_event.dart';
import 'package:kimchi_client/features/home/presentation/screens/home_screen.dart';
import 'package:kimchi_client/features/orders/domain/entities/order.dart';
import 'package:kimchi_client/features/orders/presentation/bloc/orders_bloc.dart';
import 'package:kimchi_client/widgets/dish_card.dart';

import '../support/api_json_fakes.dart';
import '../support/app_harness.dart';
import '../support/bloc_fakes.dart';
import '../support/orders_fakes.dart';

/// Bug 3 : « Commander à nouveau » affichait 0 FCFA pour des plats mockés.
/// Le rail doit venir de l'historique serveur (unitPriceXof) et rester masqué
/// sans commande. Ici l'historique est exactement la réponse GET /orders.
class _ApiOrdersRepository extends StubOrdersRepository {
  @override
  Future<Result<OrderPage, Failure>> listOrders({
    int page = 1,
    int limit = 20,
  }) async => Success<OrderPage, Failure>(
    OrderPage(items: [apiOrderEntity()], page: page, limit: limit, total: 1),
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  Future<CartCubit> pumpHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final cart = CartCubit(storage: InMemoryCartStorage());
    final harness = AppHarness(cart: cart);
    harness.registerGlobals();
    await tester.pumpWidget(
      harness.wrap(
        MultiBlocProvider(
          providers: [
            BlocProvider<CatalogBloc>(
              create: (_) => CatalogBloc(
                repository: StubCatalogRepository(
                  zones: Success<List<Zone>, Failure>([apiZoneEntity()]),
                  restaurants: Success<RestaurantPage, Failure>(
                    RestaurantPage(
                      items: [apiRestaurantEntity()],
                      page: 1,
                      limit: 20,
                      total: 1,
                    ),
                  ),
                  menuItems: Success<List<MenuItem>, Failure>([
                    apiMenuItemEntity(),
                  ]),
                ),
              )..add(const CatalogStarted(zoneId: 'ouaga-2000')),
            ),
            BlocProvider<OrdersBloc>(
              create: (_) => OrdersBloc(
                repository: _ApiOrdersRepository(),
                pollInterval: const Duration(minutes: 10),
              )..add(const OrdersStarted()),
            ),
          ],
          child: const MaterialApp(home: Scaffold(body: HomeScreen())),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    return cart;
  }

  testWidgets('commander à nouveau : prix serveur, jamais 0 FCFA', (
    tester,
  ) async {
    final cart = await pumpHome(tester);

    expect(find.text(t('client.home.orderAgain')), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is DishCard && widget.priceLabel == formatXof(1500),
      ),
      findsWidgets,
    );
    expect(find.text(formatXof(0)), findsNothing);
    expect(find.textContaining('Chez Awa'), findsWidgets);
    expect(tester.takeException(), isNull);

    // L'ajout rapide du rail reprend le prix réellement payé (snapshot API).
    final recentDish = find.byWidgetPredicate(
      (widget) =>
          widget is DishCard &&
          widget.title == 'Riz gras' &&
          widget.priceLabel == formatXof(1500),
    );
    final card = tester.widget<DishCard>(recentDish.first);
    expect(card.onQuickAdd, isNotNull);
    // Callback direct : le rail est horizontal et la carte peut être
    // partiellement hors écran dans le tester — c'est l'action qui compte.
    card.onQuickAdd!.call();
    await tester.pump();

    expect(cart.state.lines, hasLength(1));
    expect(cart.state.lines.single.priceXof, 1500);
    expect(cart.state.lines.single.restaurantId, apiRestaurantId);
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
  });

  testWidgets('aucune commande : section commander à nouveau masquée', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final harness = AppHarness();
    harness.registerGlobals();
    // Le OrdersBloc du harness est déjà en content avec une liste vide :
    // aucune commande → aucun plat à re-commander.
    await tester.pumpWidget(
      harness.wrap(const MaterialApp(home: Scaffold(body: HomeScreen()))),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text(t('client.home.orderAgain')), findsNothing);
    expect(find.text(formatXof(0)), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    await harness.dispose();
  });
}
