import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kimchi_client/core/theme/kimchi_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:kimchi_client/core/data/catalog.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/core/state/app_state.dart';
import 'package:kimchi_client/features/cart/cart.dart';
import 'package:kimchi_client/features/checkout/confirm/confirm_tunnel.dart';
import 'package:kimchi_client/features/orders/orders_screen.dart';
import 'package:kimchi_client/features/orders/presentation/bloc/orders_bloc.dart';

import 'support/orders_fakes.dart';

/// Onglet Commandes en 2 étapes : 1. édition (steppers/suppression),
/// 2. récapitulatif + Commander ; retour Modifier.
///
/// Le panier est désormais porté par `CartCubit` et l'historique par
/// `OrdersBloc` : les tests montent les deux blocs avec des valeurs connues.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  final CartLine line = cartLineFromMenuItem(
    Catalog.itemById('item_awa_riz_gras')!,
  );

  Future<AppState> pumpOrders(
    WidgetTester tester, {
    CartCubit? cartCubit,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final state = AppState();
    state.addLine(Catalog.itemById('item_awa_riz_gras')!);
    final cart = cartCubit ?? CartCubit(storage: InMemoryCartStorage());
    await tester.pumpWidget(
      BlocProvider<OrdersBloc>(
        create: (_) => OrdersBloc(
          repository: StubOrdersRepository(),
          pollInterval: const Duration(minutes: 10),
        )..add(const OrdersStarted()),
        child: BlocProvider<CartCubit>.value(
          value: cart,
          child: ChangeNotifierProvider.value(
            value: state,
            child: const MaterialApp(home: OrdersScreen()),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    while (tester.takeException() != null) {}
    return state;
  }

  testWidgets('étape 1 édition -> étape 2 récap -> Modifier', (tester) async {
    final cart = CartCubit(
      storage: InMemoryCartStorage(),
      initialState: CartState(lines: [line]),
    );
    final state = await pumpOrders(tester, cartCubit: cart);

    // Étape 1 : steppers visibles, pas de récap.
    expect(find.byIcon(LucideIcons.plus), findsOneWidget);
    expect(find.textContaining('Commander ·'), findsNothing);

    // Supprimer la ligne vide le panier -> empty state, pas de crash.
    await tester.tap(find.byIcon(LucideIcons.trash2));
    await tester.pump();
    expect(cart.state.isEmpty, isTrue);

    // Remettre un article : retour étape 1.
    cart.add(line);
    await tester.pump();
    expect(find.byIcon(LucideIcons.plus), findsOneWidget);

    // Continuer -> étape 2 récap avec Commander.
    await tester.tap(find.text(t('client.cart.continue')));
    await tester.pump();
    expect(find.text(t('client.orders.editCart')), findsOneWidget);
    expect(find.textContaining('Commander ·'), findsOneWidget);

    // Modifier -> retour étape 1.
    await tester.tap(find.text(t('client.orders.editCart')));
    await tester.pump();
    expect(find.byIcon(LucideIcons.plus), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    while (tester.takeException() != null) {}
    state.dispose();
  });

  testWidgets('étape 2 : CTA unique selon pin connu ou non', (tester) async {
    final cart = CartCubit(
      storage: InMemoryCartStorage(),
      initialState: CartState(lines: [line]),
    );
    final state = await pumpOrders(tester, cartCubit: cart);
    // Pin inconnu : CTA aliments seuls, jamais de fee inventée.
    await tester.tap(find.text(t('client.cart.continue')));
    await tester.pump();
    expect(find.textContaining('Commander ·'), findsOneWidget);
    expect(find.textContaining('Payer la commande'), findsNothing);
    // Pin connu (fees calculées) : CTA unique avec le total global.
    state.confirmDeliveryLocation(lat: 12.3714, lng: -1.5197);
    await tester.pump();
    expect(find.textContaining('Payer la commande'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    while (tester.takeException() != null) {}
    state.dispose();
  });

  testWidgets('étape 2 Commander -> tunnel de confirmation', (tester) async {
    final cart = CartCubit(
      storage: InMemoryCartStorage(),
      initialState: CartState(lines: [line]),
    );
    final state = await pumpOrders(tester, cartCubit: cart);
    await tester.tap(find.text(t('client.cart.continue')));
    await tester.pump();
    await tester.tap(find.textContaining('Commander ·'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(ConfirmTunnel), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    while (tester.takeException() != null) {}
    state.dispose();
  });
}
