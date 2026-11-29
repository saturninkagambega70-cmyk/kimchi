import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/data/catalog.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/features/cart/cart.dart';
import 'package:kimchi_client/features/checkout/confirm/address_map_screen.dart';
import 'package:kimchi_client/features/checkout/confirm/checkout_widgets.dart';
import 'package:kimchi_client/features/checkout/confirm/confirm_tunnel.dart';

import 'support/app_harness.dart';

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
      featureFixtures: false,
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  while (tester.takeException() != null) {}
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

Future<void> _fillContact(WidgetTester tester) async {
  await tester.enterText(
    find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          w.decoration?.hintText == t('client.confirm.contactHint'),
    ),
    '70123456',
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

  testWidgets('CTA : pin puis contact puis paiement', (tester) async {
    final harness = await _pumpTunnel(tester);

    // 1. Livraison (défaut) sans pin -> demande le repère carte.
    expect(find.text(t('client.confirm.ctaPlacePin')), findsWidgets);

    // 2. Pin posé via la page carte -> demande le contact.
    await _placePin(tester);
    expect(find.text(t('client.confirm.ctaContact')), findsOneWidget);

    // 3. Contact valide -> CTA actif vers le paiement.
    await _fillContact(tester);
    expect(find.text(t('client.confirm.ctaContinue')), findsOneWidget);
    expect(harness.delivery.state.contactPhone, '70123456');

    // 4. CTA actif -> pousse le CheckoutFlow (porte identité).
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
}
