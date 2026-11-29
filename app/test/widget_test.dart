import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/data/catalog.dart';
import 'package:kimchi_client/core/domain/delivery.dart';
import 'package:kimchi_client/core/domain/phone.dart';
import 'package:kimchi_client/core/models/models.dart';
import 'package:kimchi_client/core/state/app_state.dart';
import 'package:kimchi_client/core/utils/money.dart';

void main() {
  test('formatXof — portage exact du web (restaurant.test.ts)', () {
    expect(formatXof(0), '0\u00A0FCFA');
    expect(formatXof(500), '500\u00A0FCFA');
    expect(formatXof(2500), '2\u00A0500\u00A0FCFA');
    expect(formatXof(1250000), '1\u00A0250\u00A0000\u00A0FCFA');
  });

  test('normalizePhone accepte 8 chiffres, 0, 226 et 00226', () {
    expect(normalizePhone('70 12 34 56'), '+22670123456');
    expect(normalizePhone('070123456'), '+22670123456');
    expect(normalizePhone('22670123456'), '+22670123456');
    expect(normalizePhone('0022670123456'), '+22670123456');
    expect(normalizePhone('70 00 00 00'), '+22670000000');
    expect(normalizePhone('abc'), isNull);
  });

  test('maskPhone masque le milieu', () {
    expect(maskPhone('+22670123456'), '+226 70••••56');
  });

  test('addLine merges quantity and keeps a new note', () {
    final state = AppState();
    addTearDown(state.dispose);
    final item = Catalog.itemById('item_awa_riz_gras')!;
    state.addLine(item, note: 'sans oignon');
    state.addLine(item, quantity: 2);
    expect(state.cartCount, 3);
    expect(state.cartLines.single.note, 'sans oignon');
    state.addLine(item, note: 'bien cuit');
    expect(state.cartLines.single.note, 'bien cuit');
  });

  test('multi-restos : ajout sans vidage, groupes + cumuls (int XOF)', () {
    final state = AppState();
    addTearDown(state.dispose);
    state.addLine(Catalog.itemById('item_awa_riz_gras')!);
    state.addLine(Catalog.itemById('item_baobab_poulet_braise')!);
    expect(state.cartRestaurantIds, ['rest_chez_awa', 'rest_le_baobab']);
    expect(state.cartLines, hasLength(2));
    expect(state.totalItemCount, 2);
    expect(state.subtotalXofByRestaurant('rest_chez_awa'), 2500);
    expect(state.grandTotalXof, greaterThan(2500));
  });

  test('setLineNote can clear a note', () {
    final state = AppState();
    addTearDown(state.dispose);
    final item = Catalog.itemById('item_awa_bissap')!;
    state.addLine(item, note: 'glace');
    state.setLineNote(item.id, '');
    expect(state.cartLines.single.note, isNull);
  });

  test('placeOrders vide le panier : N commandes, fees propres', () {
    final state = AppState();
    addTearDown(state.dispose);
    state.addLine(Catalog.itemById('item_awa_riz_gras')!);
    state.addLine(Catalog.itemById('item_baobab_poulet_braise')!);
    state.confirmDeliveryLocation(lat: 12.3714, lng: -1.5197);
    final created = state.placeOrders(
      paymentMode: PaymentMode.prepaidOrange,
      addressHint: 'portail rouge',
    );
    expect(created, hasLength(2));
    expect(created.map((o) => o.restaurantId), [
      'rest_chez_awa',
      'rest_le_baobab',
    ]);
    expect(created.every((o) => o.status == OrderStatus.placed), isTrue);
    expect(created.first.addressHint, 'portail rouge');
    expect(created.first.totalXof, 2500 + 1000);
    expect(state.cartEmpty, isTrue);
    expect(state.lastPaymentProvider, PaymentMode.prepaidOrange);
  });

  test('checkoutSummary : cumuls int, min par groupe, fee 0 sans pin', () {
    final state = AppState();
    addTearDown(state.dispose);
    state.addLine(Catalog.itemById('item_awa_riz_gras')!);
    state.addLine(Catalog.itemById('item_baobab_gingembre')!);
    final summary = state.checkoutSummary;
    expect(summary.groups, hasLength(2));
    expect(summary.totalItemsCount, 2);
    expect(summary.totalFoodXof, 2500 + 600);
    expect(summary.totalDeliveryFeeXof, 0);
    expect(summary.grandTotalXof, 3100);
    // Gingembre (600) < min Baobab (1 500).
    expect(summary.allMinOrdersMet, isFalse);
    state.confirmDeliveryLocation(lat: 12.3714, lng: -1.5197);
    final withFees = state.checkoutSummary;
    expect(withFees.totalDeliveryFeeXof, 2000);
    expect(withFees.grandTotalXof, 3100 + 2000);
  });

  test('confirmDeliveryLocation — in-zone pin sets fee gate', () {
    final state = AppState();
    addTearDown(state.dispose);
    state.addLine(Catalog.itemById('item_awa_riz_gras')!);
    // Centre Chez Awa (seed) — distance ~0 → 1 000 FCFA.
    final decisions = state.confirmDeliveryLocation(
      lat: 12.3714,
      lng: -1.5197,
      landmark: 'portail rouge',
    );
    expect(decisions['rest_chez_awa'], isA<DeliveryDeliverable>());
    expect(state.deliveryGateSatisfied, isTrue);
    expect(state.deliveryFees['rest_chez_awa'], 1000);
    expect(state.deliveryLandmark, 'portail rouge');
  });

  test('confirmDeliveryLocation — far pin is blocked', () {
    final state = AppState();
    addTearDown(state.dispose);
    state.addLine(Catalog.itemById('item_awa_riz_gras')!);
    final decisions = state.confirmDeliveryLocation(lat: 13.5, lng: -2.0);
    expect(decisions['rest_chez_awa'], isA<DeliveryBlocked>());
    expect(state.deliveryGateSatisfied, isFalse);
  });

  test('updateAccountName ignores too-short names', () {
    final state = AppState();
    addTearDown(state.dispose);
    state.signIn('+22670123456');
    state.updateAccountName('A');
    expect(state.accountName, isNull);
    state.updateAccountName('Awa');
    expect(state.accountName, 'Awa');
  });
}
