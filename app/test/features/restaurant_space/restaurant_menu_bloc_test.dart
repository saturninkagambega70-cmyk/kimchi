import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/features/restaurant_space/domain/entities/restaurant_menu.dart';
import 'package:kimchi_client/features/restaurant_space/presentation/bloc/restaurant_menu_bloc.dart';

import 'fakes.dart';

void main() {
  blocTest<RestaurantMenuBloc, RestaurantMenuState>(
    'démarrage : catégories + plats du restaurant du compte',
    build: () =>
        RestaurantMenuBloc(repository: StubRestaurantSpaceRepository()),
    act: (bloc) => bloc.add(const RestaurantMenuStarted('rest_1')),
    expect: () => [
      isA<RestaurantMenuState>().having(
        (state) => state.status,
        'statut',
        RestaurantMenuStatus.loading,
      ),
      isA<RestaurantMenuState>()
          .having(
            (state) => state.status,
            'statut',
            RestaurantMenuStatus.content,
          )
          .having((state) => state.categories, 'catégories', hasLength(1))
          .having((state) => state.items, 'plats', hasLength(1)),
    ],
    verify: (bloc) {
      final repo = bloc.repository as StubRestaurantSpaceRepository;
      expect(repo.lastMenuRestaurantId, 'rest_1');
      expect(repo.categoriesCalls, 1);
      expect(repo.itemsCalls, 1);
    },
  );

  blocTest<RestaurantMenuBloc, RestaurantMenuState>(
    'création : catégorie puis plat ajoutés au menu',
    build: () => RestaurantMenuBloc(
      repository: StubRestaurantSpaceRepository(),
      restaurantId: 'rest_1',
    ),
    seed: () => const RestaurantMenuState(
      status: RestaurantMenuStatus.content,
      categories: [MenuCategory(id: 'cat_1', name: 'Plats')],
      items: [
        MenuItem(
          id: 'item_1',
          categoryId: 'cat_1',
          name: 'Riz gras',
          priceXof: 1500,
        ),
      ],
    ),
    act: (bloc) async {
      bloc
        ..add(const MenuCategoryCreated('Grillades'))
        ..add(
          const MenuItemCreated(
            MenuItemInput(categoryId: 'cat_1', name: 'Alloco', priceXof: 2000),
          ),
        );
    },
    expect: () => [
      isA<RestaurantMenuState>().having(
        (state) => state.pending,
        'en cours',
        isTrue,
      ),
      isA<RestaurantMenuState>()
          .having((state) => state.categories, 'catégories', hasLength(2))
          .having((state) => state.pending, 'en cours', isFalse),
      isA<RestaurantMenuState>().having(
        (state) => state.pending,
        'en cours',
        isTrue,
      ),
      isA<RestaurantMenuState>()
          .having((state) => state.items, 'plats', hasLength(2))
          .having((state) => state.items.last.name, 'dernier plat', 'Alloco')
          .having((state) => state.pending, 'en cours', isFalse),
    ],
    verify: (bloc) {
      final repo = bloc.repository as StubRestaurantSpaceRepository;
      expect(repo.createCategoryCalls, 1);
      expect(repo.createItemCalls, 1);
    },
  );

  blocTest<RestaurantMenuBloc, RestaurantMenuState>(
    'disponibilité : retour visuel immédiat puis valeur serveur',
    build: () => RestaurantMenuBloc(
      repository: StubRestaurantSpaceRepository(),
      restaurantId: 'rest_1',
    ),
    seed: () => const RestaurantMenuState(
      status: RestaurantMenuStatus.content,
      items: [
        MenuItem(
          id: 'item_1',
          categoryId: 'cat_1',
          name: 'Riz gras',
          priceXof: 1500,
        ),
      ],
    ),
    act: (bloc) async {
      bloc.add(
        const MenuItemUpdated('item_1', <String, dynamic>{'available': false}),
      );
    },
    expect: () => [
      isA<RestaurantMenuState>()
          .having((state) => state.items.single.available, 'optimiste', isFalse)
          .having((state) => state.pending, 'en cours', isTrue),
      isA<RestaurantMenuState>()
          .having((state) => state.items.single.available, 'serveur', isFalse)
          .having((state) => state.pending, 'en cours', isFalse),
    ],
  );

  blocTest<RestaurantMenuBloc, RestaurantMenuState>(
    'suppression : retrait optimiste puis confirmation serveur',
    build: () => RestaurantMenuBloc(
      repository: StubRestaurantSpaceRepository(),
      restaurantId: 'rest_1',
    ),
    seed: () => const RestaurantMenuState(
      status: RestaurantMenuStatus.content,
      items: [
        MenuItem(
          id: 'item_1',
          categoryId: 'cat_1',
          name: 'Riz gras',
          priceXof: 1500,
        ),
      ],
    ),
    act: (bloc) async {
      bloc.add(const MenuItemDeleted('item_1'));
    },
    expect: () => [
      isA<RestaurantMenuState>()
          .having((state) => state.items, 'optimiste', isEmpty)
          .having((state) => state.pending, 'en cours', isTrue),
      isA<RestaurantMenuState>()
          .having((state) => state.items, 'serveur', isEmpty)
          .having((state) => state.pending, 'en cours', isFalse),
    ],
  );

  blocTest<RestaurantMenuBloc, RestaurantMenuState>(
    'échec réseau : état failure, menu conservé',
    build: () => RestaurantMenuBloc(
      repository: StubRestaurantSpaceRepository(
        menuFailure: const NetworkFailure(),
      ),
    ),
    act: (bloc) => bloc.add(const RestaurantMenuStarted('rest_1')),
    expect: () => [
      isA<RestaurantMenuState>().having(
        (state) => state.status,
        'statut',
        RestaurantMenuStatus.loading,
      ),
      isA<RestaurantMenuState>()
          .having(
            (state) => state.status,
            'statut',
            RestaurantMenuStatus.failure,
          )
          .having((state) => state.failure, 'erreur', isA<NetworkFailure>()),
    ],
  );
}
