import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/features/cart/data/cart_storage.dart';
import 'package:kimchi_client/features/cart/domain/entities/cart_line.dart';
import 'package:kimchi_client/features/cart/presentation/bloc/cart_cubit.dart';

const _awa = CartLine(
  itemId: 'item_awa_riz_gras',
  restaurantId: 'rest_chez_awa',
  name: 'Riz gras',
  priceXof: 2500,
  quantity: 1,
  photo: 'assets/photos/riz-gras.jpg',
);

const _baobab = CartLine(
  itemId: 'item_baobab_jus_gingembre',
  restaurantId: 'rest_le_baobab',
  name: 'Jus de gingembre',
  priceXof: 600,
  quantity: 1,
  photo: 'assets/photos/jus-gingembre.jpg',
);

void main() {
  blocTest<CartCubit, CartState>(
    'add : fusionne les lignes, entiers XOF et restaurant actif',
    build: () => CartCubit(storage: InMemoryCartStorage()),
    act: (cubit) async {
      cubit.add(_awa);
      cubit.add(_awa.copyWith(quantity: 2));
      cubit.add(_baobab);
    },
    expect: () => [
      isA<CartState>()
          .having((s) => s.lines, 'lignes', hasLength(1))
          .having((s) => s.subtotalXof, 'sous-total', 2500)
          .having((s) => s.activeRestaurantId, 'resto', 'rest_chez_awa'),
      isA<CartState>()
          .having((s) => s.lines, 'lignes', hasLength(1))
          .having((s) => s.itemCount, 'quantité', 3)
          .having((s) => s.subtotalXof, 'sous-total', 7500),
      isA<CartState>()
          .having((s) => s.lines, 'lignes', hasLength(2))
          .having((s) => s.restaurantIds, 'groupes', hasLength(2))
          .having((s) => s.subtotalXof, 'sous-total', 8100)
          .having((s) => s.activeRestaurantId, 'resto', 'rest_le_baobab'),
    ],
  );

  blocTest<CartCubit, CartState>(
    'setQuantity/remove/clear : sous-total recalculé, vidage complet',
    build: () => CartCubit(
      storage: InMemoryCartStorage([_awa, _baobab]),
      initialState: CartState(lines: const [_awa, _baobab]),
    ),
    act: (cubit) async {
      cubit.setQuantity(_awa.itemId, 3);
      cubit.remove(_baobab.itemId);
      cubit.clear();
    },
    expect: () => [
      isA<CartState>()
          .having((s) => s.subtotalXof, 'sous-total', 7500 + 600)
          .having((s) => s.itemCount, 'quantité', 4),
      isA<CartState>()
          .having((s) => s.lines, 'lignes', hasLength(1))
          .having((s) => s.subtotalXof, 'sous-total', 7500),
      isA<CartState>()
          .having((s) => s.isEmpty, 'vide', isTrue)
          .having((s) => s.activeRestaurantId, 'resto', isNull),
    ],
  );

  blocTest<CartCubit, CartState>(
    'changeRestaurant : ne vide pas les groupes existants',
    build: () => CartCubit(
      storage: InMemoryCartStorage(),
      initialState: const CartState(lines: [_awa, _baobab]),
    ),
    act: (cubit) => cubit.changeRestaurant('rest_le_baobab'),
    expect: () => [
      isA<CartState>()
          .having((s) => s.restaurantIds, 'groupes', hasLength(2))
          .having((s) => s.activeRestaurantId, 'resto', 'rest_le_baobab'),
    ],
  );

  test('load : restaure les lignes persistées', () async {
    final storage = InMemoryCartStorage([_awa]);
    final cubit = CartCubit(storage: storage);
    await cubit.load();
    expect(cubit.state.lines, const [_awa]);
    expect(cubit.state.subtotalXof, 2500);
    await cubit.close();
  });

  blocTest<CartCubit, CartState>(
    'rollback : une écriture locale ratée restaure l’état précédent',
    build: () => CartCubit(storage: const FailingCartStorage()),
    act: (cubit) => cubit.add(_awa),
    expect: () => [
      isA<CartState>().having((s) => s.lines, 'optimiste', hasLength(1)),
      isA<CartState>()
          .having((s) => s.lines, 'rollback', isEmpty)
          .having((s) => s.status, 'statut', CartStatus.error)
          .having((s) => s.error, 'erreur', 'cart_persist_failed'),
    ],
  );
}
