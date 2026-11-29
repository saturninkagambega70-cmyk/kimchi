import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/features/auth/presentation/screens/login_screen.dart';
import 'package:kimchi_client/features/favorites/domain/entities/favorite.dart';
import 'package:kimchi_client/features/favorites/domain/repositories/favorites_repository.dart';
import 'package:kimchi_client/features/favorites/presentation/bloc/favorites_bloc.dart';
import 'package:kimchi_client/features/orders/domain/entities/order.dart';
import 'package:kimchi_client/features/orders/presentation/bloc/checkout_bloc.dart';
import 'package:kimchi_client/features/restaurant/domain/entities/restaurant_detail.dart';
import 'package:kimchi_client/features/restaurant/domain/repositories/restaurant_repository.dart';
import 'package:kimchi_client/features/restaurant/presentation/bloc/item_bloc.dart';
import 'package:kimchi_client/widgets/favorite_button.dart';

import '../support/api_json_fakes.dart' as api;
import '../support/app_harness.dart';
import '../support/orders_fakes.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  group('Bug 1 — favoris cœur', () {
    const target = FavoriteTarget.restaurant(api.apiRestaurantId);

    blocTest<FavoritesBloc, FavoritesState>(
      '422 ObjectId : rollback + failedKey exposé pour SnackBar',
      build: () => FavoritesBloc(
        repository: _FavRepo(
          addFailure: const ServerFailure(
            'ObjectId invalide',
            statusCode: 422,
            code: 'validation',
          ),
        ),
      ),
      seed: () => const FavoritesState(status: FavoritesStatus.content),
      act: (bloc) => bloc.add(const FavoriteToggled(target)),
      expect: () => [
        isA<FavoritesState>()
            .having(
              (s) => s.isRestaurantFavorite(api.apiRestaurantId),
              'fav',
              true,
            )
            .having((s) => s.failedKey, 'failedKey', isNull),
        isA<FavoritesState>()
            .having(
              (s) => s.isRestaurantFavorite(api.apiRestaurantId),
              'fav',
              false,
            )
            .having((s) => s.failedKey, 'failedKey', target.key)
            .having((s) => s.failure, 'failure', isA<ServerFailure>()),
      ],
    );

    blocTest<FavoritesBloc, FavoritesState>(
      '401 : rollback + failedKey exposé pour SnackBar de reconnexion',
      build: () => FavoritesBloc(
        repository: _FavRepo(
          addFailure: const AuthFailure('session expirée', statusCode: 401),
        ),
      ),
      seed: () => const FavoritesState(status: FavoritesStatus.content),
      act: (bloc) => bloc.add(const FavoriteToggled(target)),
      expect: () => [
        isA<FavoritesState>().having(
          (s) => s.isRestaurantFavorite(api.apiRestaurantId),
          'fav',
          true,
        ),
        isA<FavoritesState>()
            .having(
              (s) => s.isRestaurantFavorite(api.apiRestaurantId),
              'fav',
              false,
            )
            .having((s) => s.failedKey, 'failedKey', target.key)
            .having((s) => s.failure, 'failure', isA<AuthFailure>()),
      ],
    );

    testWidgets('échec 401 : SnackBar explicite + action connexion', (
      tester,
    ) async {
      final repo = _FavRepo(
        addFailure: const AuthFailure('session expirée', statusCode: 401),
      );
      final bloc = FavoritesBloc(repository: repo);
      addTearDown(bloc.close);
      bloc.emit(const FavoritesState(status: FavoritesStatus.content));
      final harness = AppHarness();
      harness.registerGlobals();
      addTearDown(harness.dispose);

      await tester.pumpWidget(
        harness.wrap(
          MaterialApp(
            home: BlocProvider<FavoritesBloc>.value(
              value: bloc,
              child: Scaffold(
                body: Center(
                  child: FavoriteButton(restaurantId: api.apiRestaurantId),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byType(FavoriteButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text(t('auth.errors.sessionExpired')), findsOneWidget);
      expect(find.text(t('account.signIn')), findsWidgets);

      await tester.tap(find.text(t('account.signIn')).last);
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.byType(LoginScreen), findsOneWidget);
    });
  });

  group('Bug 2 — navigation plat', () {
    blocTest<ItemBloc, ItemState>(
      '404 item garde le message "Plat introuvable"',
      build: () => ItemBloc(repository: _FailingItemRepository()),
      act: (bloc) => bloc.add(
        const ItemOpened(api.apiMenuItemId, restaurantId: api.apiRestaurantId),
      ),
      expect: () => [
        isA<ItemState>().having((s) => s.status, 'status', ItemStatus.loading),
        isA<ItemState>()
            .having((s) => s.status, 'status', ItemStatus.failure)
            .having(
              (s) => s.failure,
              'failure',
              isA<ServerFailure>().having(
                (f) => f.statusCode,
                'statusCode',
                404,
              ),
            ),
      ],
    );
  });

  group('Bug 3 — checkout erreur visible', () {
    blocTest<CheckoutBloc, CheckoutState>(
      'rejette un id legacy avant tout POST réseau',
      build: () => CheckoutBloc(repository: StubOrdersRepository()),
      act: (bloc) => bloc.add(
        const CheckoutSubmittedAll([
          CreateOrderInput(
            restaurantId: 'rest_chez_awa',
            items: [CreateOrderItem(menuItemId: 'item_awa_riz_gras', qty: 1)],
            fulfillmentMode: FulfillmentMode.delivery,
            paymentMethod: PaymentMethod.mobileMoney,
            address: 'Portail rouge',
          ),
        ]),
      ),
      expect: () => [
        isA<CheckoutState>()
            .having((s) => s.status, 'status', CheckoutStatus.failure)
            .having(
              (s) => s.failure,
              'failure',
              isA<ServerFailure>().having(
                (f) =>
                    f.fieldErrors.any((e) => e.message == 'invalid_object_id'),
                'invalid_object_id',
                true,
              ),
            ),
      ],
      verify: (bloc) =>
          expect((bloc.repository as StubOrdersRepository).createCalls, 0),
    );

    test('expose le message API réel via l’état bloc', () async {
      final repo = StubOrdersRepository(
        createFailure: const ServerFailure(
          'Ce restaurant ne prend pas de commande actuellement',
          statusCode: 409,
          code: 'conflict',
        ),
      );
      final bloc = CheckoutBloc(repository: repo);
      final done = bloc.stream.firstWhere(
        (s) =>
            s.status == CheckoutStatus.success ||
            s.status == CheckoutStatus.failure,
      );
      bloc.add(
        const CheckoutSubmittedAll([
          CreateOrderInput(
            restaurantId: api.apiRestaurantId,
            items: [CreateOrderItem(menuItemId: api.apiMenuItemId, qty: 1)],
            fulfillmentMode: FulfillmentMode.delivery,
            paymentMethod: PaymentMethod.mobileMoney,
            address: 'Portail rouge',
            contactPhone: '+22670123456',
          ),
        ]),
      );
      final result = await done;
      expect(result.failure, isA<ServerFailure>());
      expect(
        (result.failure as ServerFailure).message,
        'Ce restaurant ne prend pas de commande actuellement',
      );
      await bloc.close();
    });
  });
}

class _FavRepo implements FavoritesRepository {
  _FavRepo({this.addFailure});
  Failure? addFailure;
  @override
  Future<Result<List<Favorite>, Failure>> load() async =>
      const Success<List<Favorite>, Failure>(<Favorite>[]);
  @override
  Future<Result<Favorite, Failure>> add(FavoriteTarget target) async {
    if (addFailure != null) {
      return FailureResult<Favorite, Failure>(addFailure!);
    }
    return Success<Favorite, Failure>(Favorite(target: target, id: target.key));
  }

  @override
  Future<Result<void, Failure>> remove(FavoriteTarget target) async =>
      const Success<void, Failure>(null);
}

class _FailingItemRepository implements RestaurantRepository {
  @override
  Future<Result<RestaurantDetail, Failure>> detail(String restaurantId) async =>
      const FailureResult<RestaurantDetail, Failure>(
        ServerFailure(
          'Restaurant introuvable',
          statusCode: 404,
          code: 'not_found',
        ),
      );

  @override
  Future<Result<ItemDetail, Failure>> item(
    String itemId, {
    String? restaurantId,
  }) async => const FailureResult<ItemDetail, Failure>(
    ServerFailure('Plat introuvable', statusCode: 404, code: 'not_found'),
  );
}
