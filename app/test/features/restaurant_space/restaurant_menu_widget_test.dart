import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/features/restaurant_space/presentation/bloc/restaurant_menu_bloc.dart';
import 'package:kimchi_client/features/restaurant_space/presentation/screens/restaurant_menu_screen.dart';
import 'package:kimchi_client/features/restaurant_space/presentation/widgets/order_customer_info.dart';

import 'fakes.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  testWidgets('la fiche commande affiche le snapshot client et le repère', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: OrderCustomerInfo(order: testRestaurantOrder)),
      ),
    );
    expect(find.text('Client Démo · +22670123456'), findsOneWidget);
    expect(
      find.text(
        '${t('restaurant.orders.landmark')} : Portail rouge, Ouaga 2000',
      ),
      findsOneWidget,
    );
    expect(find.text('Riz gras'), findsOneWidget);
    expect(
      find.text(t('restaurant.orders.quantity', {'qty': '2'})),
      findsOneWidget,
    );
  });

  testWidgets('menu : catégories, plats et bascule de disponibilité', (
    tester,
  ) async {
    final repository = StubRestaurantSpaceRepository();
    final bloc = RestaurantMenuBloc(repository: repository);
    addTearDown(bloc.close);
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<RestaurantMenuBloc>.value(
          value: bloc,
          child: const RestaurantMenuScreen(restaurantId: 'rest_1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(t('restaurant.menu.title'), skipOffstage: false),
      findsWidgets,
    );
    expect(find.text('Plats'), findsWidgets);
    expect(find.text('Riz gras'), findsOneWidget);
    expect(repository.itemsCalls, 1);

    await tester.tap(find.text(t('restaurant.menu.item.available')));
    await tester.pumpAndSettle();

    expect(repository.updateItemCalls, 1);
    expect(repository.lastMenuRestaurantId, 'rest_1');
    expect(find.text(t('restaurant.menu.item.unavailable')), findsOneWidget);
  });
}
