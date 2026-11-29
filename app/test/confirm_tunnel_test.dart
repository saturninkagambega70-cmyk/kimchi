import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/data/catalog.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/features/auth/domain/entities/auth_session.dart';
import 'package:kimchi_client/features/cart/presentation/cart.dart';
import 'package:kimchi_client/features/catalog/domain/entities/catalog_entities.dart';
import 'package:kimchi_client/features/catalog/presentation/bloc/catalog_bloc.dart';
import 'package:kimchi_client/features/catalog/presentation/bloc/catalog_event.dart';
import 'package:kimchi_client/features/checkout/presentation/screens/checkout_flow.dart';
import 'package:kimchi_client/features/checkout/presentation/screens/address_map_screen.dart';
import 'package:kimchi_client/features/checkout/presentation/widgets/checkout_widgets.dart';
import 'package:kimchi_client/features/checkout/presentation/screens/confirm_tunnel.dart';
import 'package:kimchi_client/features/orders/presentation/bloc/checkout_bloc.dart';

import 'support/api_json_fakes.dart';
import 'support/app_harness.dart';
import 'support/bloc_fakes.dart';
import 'support/orders_fakes.dart';

/// Tunnel de confirmation multi-restos : pin partagé, fulfillment par groupe,
/// CTA contextuel, bascule vers le CheckoutFlow existant.
Future<AppHarness> _pumpTunnel(
  WidgetTester tester, {
  bool twoGroups = false,
}) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final lines = <CartLine>[
    cartLineFromMenuItem(Catalog.itemById('item_awa_riz_gras')!),
    if (twoGroups)
      // Jus de gingembre (600) < min Baobab (1 500) : groupe sous le minimum.
      cartLineFromMenuItem(Catalog.itemById('item_baobab_gingembre')!),
  ];
  final cart = CartCubit(
    storage: InMemoryCartStorage(),
    initialState: CartState(lines: lines),
  );
  final harness = AppHarness(cart: cart);
  harness.registerGlobals();
  await tester.pumpWidget(
    harness.wrap(
      const MaterialApp(home: ConfirmTunnel()),
      // Le tunnel résout ses groupes via CatalogBloc (API d'abord).
      featureFixtures: true,
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  while (tester.takeException() != null) {}
  return harness;
}

/// Panier API (ObjectId) + catalogue de la zone active : exactement le cas
/// production qui faisait échouer le gate du tunnel.
Future<AppHarness> _pumpApiTunnel(
  WidgetTester tester, {
  AuthUser? user,
  CheckoutBloc? checkout,
}) async {
  // Grand écran de test : le CheckoutFlow (étape suivante) a des libellés
  // longs qui débordent sous les petites largeurs de test.
  tester.view.physicalSize = const Size(800, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final catalog = CatalogBloc(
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
      menuItems: Success<List<MenuItem>, Failure>([apiMenuItemEntity()]),
    ),
  )..add(CatalogStarted(zoneId: apiZoneEntity().id));
  final line = CartLine(
    itemId: apiMenuItemId,
    restaurantId: apiRestaurantId,
    name: 'Riz gras',
    priceXof: 2500,
    quantity: 1,
    photo: 'assets/photos/riz-gras.jpg',
  );
  final cart = CartCubit(
    storage: InMemoryCartStorage(),
    initialState: CartState(lines: [line]),
  );
  final harness = AppHarness(
    cart: cart,
    catalogBloc: catalog,
    user: user,
    checkout: checkout,
  );
  harness.registerGlobals();
  await tester.pumpWidget(
    harness.wrap(const MaterialApp(home: ConfirmTunnel())),
  );
  await tester.pumpAndSettle();
  expect(harness.catalog.state.restaurants, hasLength(1));
  return harness;
}

Future<void> _placePin(WidgetTester tester) async {
  await tester.ensureVisible(find.byType(DeliveryAddressCard));
  await tester.pumpAndSettle();
  await tester.tap(find.byType(DeliveryAddressCard));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  expect(find.byType(AddressMapScreen), findsOneWidget);
  await tester.enterText(
    find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          w.decoration?.hintText == t('client.address.add_landmark'),
    ),
    'Portail rouge',
  );
  await tester.tap(find.text(t('client.address.confirm_position')));
  await tester.pumpAndSettle();
  expect(find.byType(AddressMapScreen), findsNothing);
}

Future<void> _fillAddress(WidgetTester tester, String address) async {
  await tester.enterText(
    find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          w.decoration?.hintText == t('client.confirm.addressHint'),
    ),
    address,
  );
  await tester.pump();
}

Future<void> _fillContact(
  WidgetTester tester, [
  String phone = '70123456',
]) async {
  await tester.enterText(
    find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          w.decoration?.hintText == t('client.confirm.contactHint'),
    ),
    phone,
  );
  await tester.pump();
}

Future<void> _drain(WidgetTester tester, AppHarness harness) async {
  await tester.pump(const Duration(seconds: 2));
  while (tester.takeException() != null) {}
  await harness.dispose();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  testWidgets('CTA : adresse texte suffit, carte optionnelle, puis paiement', (
    tester,
  ) async {
    final harness = await _pumpTunnel(tester);

    // 1. Livraison (défaut) sans adresse -> demande l'adresse, pas le pin.
    expect(find.text(t('client.confirm.ctaAddress')), findsOneWidget);
    expect(find.text(t('client.confirm.mapOptional')), findsOneWidget);

    // 2. Adresse texte seule : le pin n'est pas requis.
    await _fillAddress(tester, '12 rue desBananes, Ouaga 2000');
    expect(harness.delivery.state.hasDeliveryAddress, isTrue);
    expect(find.text(t('client.confirm.ctaContact')), findsOneWidget);

    // 3. Carte optionnelle : la poser ne casse pas la validation.
    await _placePin(tester);
    expect(find.text(t('client.confirm.ctaContact')), findsOneWidget);

    // 4. Contact valide -> CTA actif vers le paiement.
    await _fillContact(tester);
    expect(find.text(t('client.confirm.ctaContinue')), findsOneWidget);
    expect(harness.delivery.state.contactPhone, '70123456');

    // 5. CTA actif -> pousse le CheckoutFlow (porte identité).
    await tester.tap(find.text(t('client.confirm.ctaContinue')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    while (tester.takeException() != null) {}
    expect(find.text(t('client.checkout.title')), findsOneWidget);
    await _drain(tester, harness);
  });

  testWidgets('2 groupes : fees par resto, CTA bloqué si min manque', (
    tester,
  ) async {
    final harness = await _pumpTunnel(tester, twoGroups: true);

    // Deux blocs fulfillment (un par groupe).
    expect(find.text(t('client.confirm.deliveryTitle')), findsNWidgets(2));
    await _placePin(tester);
    await _fillContact(tester);
    await tester.pump();

    // Baobab : 1 plat sous le min (1 500) -> CTA inactif.
    expect(
      harness.delivery.groupValid(
        'rest_le_baobab',
        subtotalXof: harness.cart.state.subtotalXofByRestaurant(
          'rest_le_baobab',
        ),
      ),
      isFalse,
    );
    final cta = find.text(t('client.confirm.ctaContinue'));
    expect(cta, findsOneWidget);
    await tester.tap(cta);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    // Pas de navigation : on reste dans le tunnel.
    expect(find.text(t('client.checkout.title')), findsNothing);

    // Repère + fee du groupe livré visibles.
    expect(find.textContaining('FCFA'), findsWidgets);
    await _drain(tester, harness);
  });

  testWidgets('Retrait : pas de bloc adresse, frais masques', (tester) async {
    final harness = await _pumpTunnel(tester);
    await tester.tap(find.text(t('client.confirm.pickupTitle')));
    await tester.pump();
    // Pas de carte ni de repère en Retrait.
    expect(find.byType(DeliveryAddressCard), findsNothing);
    expect(find.text(t('client.confirm.addressTitle')), findsNothing);
    // Le résumé masque les frais de livraison en Retrait.
    expect(find.text(t('client.cart.fee')), findsNothing);
    await _drain(tester, harness);
  });

  /// Régression : le panier API porte un ObjectId, pas `rest_chez_awa`. Sans
  /// reconnaissance du catalogue actif, `groupValid` renvoyait false et le
  /// CTA affichait « Réessayer la vérification » au lieu d'ouvrir le paiement.
  testWidgets(
    'Livraison + texte KOUDOUGOU + contact 71007070, sans pin : CTA → Paiement',
    (tester) async {
      final harness = await _pumpApiTunnel(tester);

      // Livraison est le mode par défaut ; aucun pin carte n'est posé.
      await _fillAddress(tester, 'KOUDOUGOU');
      await _fillContact(tester, '71007070');
      expect(harness.delivery.state.pin, isNull);
      expect(find.text(t('client.confirm.ctaContinue')), findsOneWidget);

      await tester.tap(find.text(t('client.confirm.ctaContinue')));
      await tester.pumpAndSettle();

      // Arrivée sur l'étape Paiement, sans SnackBar de vérification carte.
      expect(find.byType(CheckoutFlow), findsOneWidget);
      expect(find.text(t('client.confirm.retryCheck')), findsNothing);
      // Le palier de la zone active est appliqué, sans géocodage.
      expect(harness.delivery.state.fees[apiRestaurantId], 500);
      await _drain(tester, harness);
    },
  );

  /// Le contact local 8 chiffres doit aussi arriver normalisé dans le draft
  /// `POST /orders`, exactement comme un numéro saisi en E.164.
  for (final rawPhone in ['71007070', '+22671007070']) {
    testWidgets('Paiement → POST /orders avec contact $rawPhone', (
      tester,
    ) async {
      final repository = StubOrdersRepository();
      final harness = await _pumpApiTunnel(
        tester,
        user: const AuthUser(id: 'user_1', email: 'a@b.c', name: 'Client'),
        checkout: CheckoutBloc(repository: repository),
      );

      await _fillAddress(tester, 'KOUDOUGOU');
      await _fillContact(tester, rawPhone);
      await tester.tap(find.text(t('client.confirm.ctaContinue')));
      await tester.pumpAndSettle();
      expect(find.byType(CheckoutFlow), findsOneWidget);

      // Utilisateur connecté : la porte identité est déjà franchie.
      await tester.tap(find.text(t('client.checkout.orange')));
      await tester.pump();
      final payCta = find.textContaining(
        t('client.checkout.payCta', {'total': ''}),
      );
      await tester.ensureVisible(payCta);
      await tester.tap(payCta);
      await tester.pump(const Duration(milliseconds: 1400));
      await tester.pumpAndSettle();

      expect(repository.createCalls, 1);
      expect(repository.lastInput?.restaurantId, apiRestaurantId);
      expect(repository.lastInput?.address, 'KOUDOUGOU');
      expect(repository.lastInput?.contactPhone, '+22671007070');
      await _drain(tester, harness);
    });
  }
}
