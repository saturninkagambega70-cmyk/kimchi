import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/data/catalog.dart';
import 'package:kimchi_client/core/domain/delivery.dart';
import 'package:kimchi_client/core/domain/phone.dart';
import 'package:kimchi_client/core/utils/money.dart';
import 'package:kimchi_client/features/account/data/profile_storage.dart';
import 'package:kimchi_client/features/account/presentation/bloc/account_bloc.dart';
import 'package:kimchi_client/features/account/presentation/bloc/account_event.dart';
import 'package:kimchi_client/features/account/presentation/bloc/account_state.dart';
import 'package:kimchi_client/features/cart/presentation/cart.dart';
import 'package:kimchi_client/features/checkout/presentation/bloc/delivery_cubit.dart';

import 'support/app_harness.dart';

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

  test('CartCubit.add fusionne quantité et conserve une nouvelle note', () {
    final cart = CartCubit(storage: InMemoryCartStorage());
    addTearDown(cart.close);
    final item = Catalog.itemById('item_awa_riz_gras')!;
    cart.add(cartLineFromMenuItem(item, note: 'sans oignon'));
    cart.add(cartLineFromMenuItem(item, quantity: 2));
    expect(cart.state.itemCount, 3);
    expect(cart.state.lines.single.note, 'sans oignon');
    cart.add(cartLineFromMenuItem(item, note: 'bien cuit'));
    expect(cart.state.lines.single.note, 'bien cuit');
  });

  test('multi-restos : ajout sans vidage, groupes + cumuls (int XOF)', () {
    final cart = CartCubit(storage: InMemoryCartStorage());
    addTearDown(cart.close);
    cart.add(cartLineFromMenuItem(Catalog.itemById('item_awa_riz_gras')!));
    cart.add(
      cartLineFromMenuItem(Catalog.itemById('item_baobab_poulet_braise')!),
    );
    expect(cart.state.restaurantIds, ['rest_chez_awa', 'rest_le_baobab']);
    expect(cart.state.lines, hasLength(2));
    expect(cart.state.itemCount, 2);
    expect(cart.state.subtotalXofByRestaurant('rest_chez_awa'), 2500);
    expect(cart.state.subtotalXof, greaterThan(2500));
  });

  test('CartCubit.setNote peut effacer une note', () {
    final cart = CartCubit(storage: InMemoryCartStorage());
    addTearDown(cart.close);
    final item = Catalog.itemById('item_awa_bissap')!;
    cart.add(cartLineFromMenuItem(item, note: 'glace'));
    cart.setNote(item.id, '');
    expect(cart.state.lines.single.note, isNull);
  });

  test('checkoutSummary : cumuls int, min par groupe, fee 0 sans pin', () {
    final delivery = DeliveryCubit();
    addTearDown(delivery.close);
    final lines = [
      cartLineFromMenuItem(Catalog.itemById('item_awa_riz_gras')!),
      cartLineFromMenuItem(Catalog.itemById('item_baobab_gingembre')!),
    ];
    final summary = delivery.checkoutSummaryFor(lines);
    expect(summary.groups, hasLength(2));
    expect(summary.totalItemsCount, 2);
    expect(summary.totalFoodXof, 2500 + 600);
    expect(summary.totalDeliveryFeeXof, 0);
    expect(summary.grandTotalXof, 3100);
    // Gingembre (600) < min Baobab (1 500).
    expect(summary.allMinOrdersMet, isFalse);

    delivery.confirmDeliveryLocation(
      lat: 12.3714,
      lng: -1.5197,
      restaurantIds: const ['rest_chez_awa', 'rest_le_baobab'],
    );
    final withFees = delivery.checkoutSummaryFor(lines);
    expect(withFees.totalDeliveryFeeXof, 2000);
    expect(withFees.grandTotalXof, 3100 + 2000);
  });

  test('confirmDeliveryLocation — in-zone pin sets fee gate', () {
    final delivery = DeliveryCubit();
    addTearDown(delivery.close);
    final decisions = delivery.confirmDeliveryLocation(
      lat: 12.3714,
      lng: -1.5197,
      landmark: 'portail rouge',
      restaurantIds: const ['rest_chez_awa'],
    );
    expect(decisions['rest_chez_awa'], isA<DeliveryDeliverable>());
    expect(
      delivery.deliveryGateSatisfied([
        cartLineFromMenuItem(Catalog.itemById('item_awa_riz_gras')!),
      ]),
      isTrue,
    );
    expect(delivery.state.fees['rest_chez_awa'], 1000);
    expect(delivery.state.landmark, 'portail rouge');
  });

  test('confirmDeliveryLocation — far pin is blocked', () {
    final delivery = DeliveryCubit();
    addTearDown(delivery.close);
    final decisions = delivery.confirmDeliveryLocation(
      lat: 13.5,
      lng: -2.0,
      restaurantIds: const ['rest_chez_awa'],
    );
    expect(decisions['rest_chez_awa'], isA<DeliveryBlocked>());
    expect(
      delivery.deliveryGateSatisfied([
        cartLineFromMenuItem(Catalog.itemById('item_awa_riz_gras')!),
      ]),
      isFalse,
    );
  });

  test(
    'AccountBloc : un nom vide est refusé, un nom valide est persisté',
    () async {
      final profile = InMemoryProfileStorage();
      final bloc = AccountBloc(
        addresses: InMemoryAddressRepository(),
        profile: profile,
      );
      addTearDown(bloc.close);
      bloc.add(const AccountNameChanged(''));
      await bloc.stream.firstWhere((s) => s.failure != null);
      expect(bloc.state.status, AccountStatus.failure);

      bloc.add(const AccountNameChanged('Awa'));
      await bloc.stream.firstWhere((s) => s.displayName == 'Awa');
      expect(await profile.readName(), 'Awa');
    },
  );
}
