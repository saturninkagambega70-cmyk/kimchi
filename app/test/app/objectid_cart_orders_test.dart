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
import 'package:kimchi_client/features/orders/presentation/screens/orders_screen.dart';

import '../support/api_json_fakes.dart';
import '../support/app_harness.dart';
import '../support/bloc_fakes.dart';

/// Bug 1 : sur /orders, un panier dont le restaurantId est un ObjectId MongoDB
/// (24 hex) ne doit plus provoquer de lookup `!` ni afficher un prix inventé.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  testWidgets('panier non vide avec ObjectId : groupe résolu, prix réel, ', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final cart = CartCubit(
      storage: InMemoryCartStorage(),
      initialState: CartState(
        lines: [
          CartLine(
            itemId: apiMenuItemId,
            restaurantId: apiRestaurantId,
            name: 'Riz gras',
            priceXof: 1500,
            quantity: 1,
            photo: 'assets/photos/riz-gras.jpg',
          ),
        ],
      ),
    );
    final harness = AppHarness(cart: cart);
    harness.registerGlobals();

    await tester.pumpWidget(
      harness.wrap(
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
          child: const MaterialApp(home: OrdersScreen()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Le restaurant du panier est retrouvé dans le catalogue API : ni nom
    // « introuvable », ni prix zéro, ni exception de lookup.
    expect(find.text('Chez Awa'), findsWidgets);
    expect(find.text(formatXof(1500)), findsWidgets);
    expect(find.text(formatXof(0)), findsNothing);
    expect(find.text(t('client.detail.notFound')), findsNothing);
    expect(tester.takeException(), isNull);

    // Étape 2 : le récapitulatif s'affiche sans crash avec un ID Mongo.
    await tester.tap(find.text(t('client.cart.continue')));
    await tester.pump();
    expect(find.text(t('client.orders.editCart')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await harness.dispose();
  });
}
