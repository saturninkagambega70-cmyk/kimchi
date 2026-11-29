import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/features/auth/domain/entities/auth_session.dart';
import 'package:kimchi_client/features/cart/presentation/cart.dart';
import 'package:kimchi_client/features/catalog/domain/entities/catalog_entities.dart';
import 'package:kimchi_client/features/catalog/presentation/bloc/catalog_bloc.dart';
import 'package:kimchi_client/features/catalog/presentation/bloc/catalog_state.dart';
import 'package:kimchi_client/features/checkout/presentation/screens/checkout_flow.dart';
import 'package:kimchi_client/features/orders/domain/entities/order.dart';
import 'package:kimchi_client/features/orders/presentation/screens/orders_screen.dart';
import 'package:kimchi_client/features/orders/presentation/bloc/checkout_bloc.dart';
import 'package:kimchi_client/features/orders/presentation/bloc/orders_bloc.dart';

import '../../support/api_json_fakes.dart' as api;
import '../../support/app_harness.dart';
import '../../support/bloc_fakes.dart';
import '../../support/orders_fakes.dart';

final _secondRestaurant = Restaurant(
  id: api.apiSecondRestaurantId,
  name: 'Le Baobab',
  zoneId: 'ouaga-2000',
  address: 'Ouaga 2000',
  phone: null,
  photos: const <String>[],
  openHourMinutes: 480,
  closeHourMinutes: 1320,
  minOrderXof: 1000,
  prepTimeMin: 20,
  deliveryFeeXof: 500,
  acceptingOrders: true,
  openNow: true,
);

Order _order({
  required String id,
  required String orderNumber,
  required String restaurantId,
}) => Order(
  id: id,
  orderNumber: orderNumber,
  restaurantId: restaurantId,
  // L'API ne renvoie pas de nom : c'est le catalogue qui doit le résoudre.
  restaurantName: '',
  items: const [
    OrderItem(
      menuItemId: api.apiMenuItemId,
      name: 'Riz gras',
      qty: 1,
      unitPriceXof: 2500,
    ),
  ],
  status: OrderStatus.placed,
  fulfillmentMode: FulfillmentMode.delivery,
  paymentMethod: PaymentMethod.mobileMoney,
  subtotalXof: 2500,
  deliveryFeeXof: 500,
  totalXof: 3000,
  placedAt: DateTime(2026, 11, 29, 12),
  statusHistory: [
    OrderCheckpoint(status: OrderStatus.placed, at: DateTime(2026, 11, 29, 12)),
  ],
  address: 'KOUDOUGOU',
);

CatalogBloc _catalogWithBothRestaurants() =>
    CatalogBloc(repository: StubCatalogRepository())..emit(
      CatalogState(
        status: CatalogStatus.content,
        restaurants: [api.apiRestaurantEntity(), _secondRestaurant],
      ),
    );

class _MultiOrdersRepository extends StubOrdersRepository {
  _MultiOrdersRepository(this._byRestaurant);

  final Map<String, Order> _byRestaurant;

  @override
  Future<Result<Order, Failure>> createOrder(CreateOrderInput input) async =>
      Success<Order, Failure>(_byRestaurant[input.restaurantId]!);
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  testWidgets('Mes commandes : nom du restaurant et référence courte', (
    tester,
  ) async {
    final orders =
        OrdersBloc(
          repository: EmptyOrdersRepository(),
          pollInterval: const Duration(minutes: 10),
        )..emit(
          OrdersState(
            status: OrdersStatus.content,
            orders: [
              _order(
                id: '6650d1b2c3d4e5f60718293e',
                orderNumber: 'KH-20261129-0001-7D14',
                restaurantId: api.apiRestaurantId,
              ),
              _order(
                id: '6650d1b2c3d4e5f60718293f',
                orderNumber: 'KH-20261129-0002-A9B0',
                restaurantId: api.apiSecondRestaurantId,
              ),
            ],
            total: 2,
          ),
        );
    addTearDown(orders.close);
    final catalog = _catalogWithBothRestaurants();
    addTearDown(catalog.close);
    final harness = AppHarness(
      user: const AuthUser(
        id: 'user_1',
        email: 'a@b.c',
        name: 'Client',
        role: AuthRole.customer,
      ),
      orders: orders,
      catalogBloc: catalog,
    );
    harness.registerGlobals();
    await tester.pumpWidget(
      harness.wrap(const MaterialApp(home: OrdersScreen())),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Chez Awa'), findsOneWidget);
    expect(find.text('Le Baobab'), findsOneWidget);
    expect(
      find.text(t('client.orders.reference', {'ref': '#7D14'})),
      findsOneWidget,
    );
    expect(
      find.text(t('client.orders.reference', {'ref': '#A9B0'})),
      findsOneWidget,
    );
    expect(find.textContaining('6650d1b2c3d4e5f60718293e'), findsNothing);
    await harness.dispose();
  });

  testWidgets(
    'confirmation multi-restaurants : pluriel, noms et refs courtes',
    (tester) async {
      final first = _order(
        id: '6650d1b2c3d4e5f60718293e',
        orderNumber: 'KH-20261129-0001-7D14',
        restaurantId: api.apiRestaurantId,
      );
      final second = _order(
        id: '6650d1b2c3d4e5f60718293f',
        orderNumber: 'KH-20261129-0002-A9B0',
        restaurantId: api.apiSecondRestaurantId,
      );
      final cart = CartCubit(
        storage: InMemoryCartStorage([
          CartLine(
            itemId: api.apiMenuItemId,
            restaurantId: api.apiRestaurantId,
            name: 'Riz gras',
            priceXof: 2500,
            quantity: 1,
            photo: 'assets/photos/riz-gras.jpg',
          ),
          CartLine(
            itemId: api.apiMenuItemId,
            restaurantId: api.apiSecondRestaurantId,
            name: 'Riz gras',
            priceXof: 2500,
            quantity: 1,
            photo: 'assets/photos/riz-gras.jpg',
          ),
        ]),
      );
      await cart.load();
      final catalog = _catalogWithBothRestaurants();
      addTearDown(catalog.close);
      final checkout = CheckoutBloc(
        repository: _MultiOrdersRepository({
          api.apiRestaurantId: first,
          api.apiSecondRestaurantId: second,
        }),
      );
      final harness = AppHarness(
        user: const AuthUser(
          id: 'user_1',
          email: 'a@b.c',
          name: 'Client',
          role: AuthRole.customer,
        ),
        cart: cart,
        catalogBloc: catalog,
        checkout: checkout,
      );
      harness.delivery
        ..setAddress('KOUDOUGOU', restaurantIds: cart.state.restaurantIds)
        ..setContactPhone('+22670123456');
      harness.registerGlobals();
      await tester.pumpWidget(
        harness.wrap(const MaterialApp(home: CheckoutFlow())),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(t('client.checkout.orange')));
      await tester.pump();
      final payCta = find.textContaining(
        t('client.checkout.payCta', {'total': ''}),
      );
      await tester.ensureVisible(payCta);
      await tester.tap(payCta);
      await tester.pumpAndSettle(const Duration(milliseconds: 1400));

      expect(tester.takeException(), isNull);
      expect(find.text(t('client.checkout.payConfirmedMany')), findsOneWidget);
      expect(find.text(t('client.checkout.payConfirmed')), findsNothing);
      expect(find.text('Chez Awa'), findsOneWidget);
      expect(find.text('Le Baobab'), findsOneWidget);
      expect(
        find.text(t('client.checkout.payReference', {'ref': '#7D14'})),
        findsOneWidget,
      );
      expect(
        find.text(t('client.checkout.payReference', {'ref': '#A9B0'})),
        findsOneWidget,
      );
      expect(find.textContaining('6650d1b2c3d4e5f60718293e'), findsNothing);
      await harness.dispose();
    },
  );
}
