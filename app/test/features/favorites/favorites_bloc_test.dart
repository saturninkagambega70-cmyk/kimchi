import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/features/favorites/domain/entities/favorite.dart';
import 'package:kimchi_client/features/favorites/domain/repositories/favorites_repository.dart';
import 'package:kimchi_client/features/favorites/presentation/bloc/favorites_bloc.dart';

/// Stub pur Dart : ni Dio ni SharedPreferences, uniquement le contrat.
class StubFavoritesRepository implements FavoritesRepository {
  StubFavoritesRepository({
    this.favorites = const <Favorite>[],
    this.loadFailure,
    this.addFailure,
    this.removeFailure,
    Favorite? added,
  }) : addedFavorite = added;

  List<Favorite> favorites;
  Failure? loadFailure;
  Failure? addFailure;
  Failure? removeFailure;
  Favorite? addedFavorite;
  int loadCalls = 0;
  int addCalls = 0;
  int removeCalls = 0;
  FavoriteTarget? lastTarget;

  @override
  Future<Result<List<Favorite>, Failure>> load() async {
    loadCalls++;
    final failure = loadFailure;
    if (failure != null) return FailureResult<List<Favorite>, Failure>(failure);
    return Success<List<Favorite>, Failure>(List.unmodifiable(favorites));
  }

  @override
  Future<Result<Favorite, Failure>> add(FavoriteTarget target) async {
    addCalls++;
    lastTarget = target;
    final failure = addFailure;
    if (failure != null) return FailureResult<Favorite, Failure>(failure);
    return Success<Favorite, Failure>(
      addedFavorite ?? Favorite(target: target, id: 'fav_${target.key}'),
    );
  }

  @override
  Future<Result<void, Failure>> remove(FavoriteTarget target) async {
    removeCalls++;
    lastTarget = target;
    final failure = removeFailure;
    if (failure != null) return FailureResult<void, Failure>(failure);
    return const Success<void, Failure>(null);
  }
}

void main() {
  const restaurantTarget = FavoriteTarget.restaurant('rest_1');
  const dishTarget = FavoriteTarget.dish('item_1');

  blocTest<FavoritesBloc, FavoritesState>(
    'toggle : state optimiste immédiat puis synchronisation depuis la réponse serveur',
    build: () => FavoritesBloc(repository: StubFavoritesRepository()),
    seed: () => const FavoritesState(status: FavoritesStatus.content),
    act: (bloc) => bloc.add(const FavoriteToggled(restaurantTarget)),
    expect: () => [
      isA<FavoritesState>()
          .having((s) => s.status, 'status', FavoritesStatus.content)
          .having((s) => s.isRestaurantFavorite('rest_1'), 'favorited', isTrue)
          .having((s) => s.pendingKeys, 'pendingKeys', {'r:rest_1'}),
      isA<FavoritesState>()
          .having((s) => s.status, 'status', FavoritesStatus.content)
          .having((s) => s.isRestaurantFavorite('rest_1'), 'favorited', isTrue)
          .having((s) => s.pendingKeys, 'pendingKeys', isEmpty)
          .having((s) => s.failure, 'failure', isNull),
    ],
    verify: (bloc) {
      final repo = bloc.repository as StubFavoritesRepository;
      expect(repo.addCalls, 1);
      expect(repo.removeCalls, 0);
      expect(repo.lastTarget, restaurantTarget);
    },
  );

  blocTest<FavoritesBloc, FavoritesState>(
    'toggle : NetworkFailure → rollback exact et failure conservé',
    build: () => FavoritesBloc(
      repository: StubFavoritesRepository(
        addFailure: const NetworkFailure(message: 'offline'),
      ),
    ),
    seed: () => const FavoritesState(
      status: FavoritesStatus.content,
      dishIds: {'item_existing'},
    ),
    act: (bloc) => bloc.add(const FavoriteToggled(dishTarget)),
    expect: () => [
      isA<FavoritesState>()
          .having((s) => s.dishIds, 'dishIds', {'item_existing', 'item_1'})
          .having((s) => s.pendingKeys, 'pendingKeys', {'d:item_1'}),
      isA<FavoritesState>()
          .having((s) => s.dishIds, 'dishIds', {'item_existing'})
          .having((s) => s.pendingKeys, 'pendingKeys', isEmpty)
          .having((s) => s.failure, 'failure', isA<NetworkFailure>()),
    ],
  );

  blocTest<FavoritesBloc, FavoritesState>(
    'toggle retrait : ServerFailure → rollback exact et failure conservé',
    build: () => FavoritesBloc(
      repository: StubFavoritesRepository(
        removeFailure: const ServerFailure('boom', statusCode: 500),
      ),
    ),
    seed: () => const FavoritesState(
      status: FavoritesStatus.content,
      restaurantIds: {'rest_keep'},
    ),
    act: (bloc) =>
        bloc.add(const FavoriteToggled(FavoriteTarget.restaurant('rest_keep'))),
    expect: () => [
      isA<FavoritesState>()
          .having((s) => s.restaurantIds, 'restaurantIds', isEmpty)
          .having((s) => s.pendingKeys, 'pendingKeys', {'r:rest_keep'}),
      isA<FavoritesState>()
          .having((s) => s.restaurantIds, 'restaurantIds', {'rest_keep'})
          .having((s) => s.pendingKeys, 'pendingKeys', isEmpty)
          .having((s) => s.failure, 'failure', isA<ServerFailure>()),
    ],
    verify: (bloc) =>
        expect((bloc.repository as StubFavoritesRepository).removeCalls, 1),
  );

  blocTest<FavoritesBloc, FavoritesState>(
    'chargement : loading puis contenu avec restaurants et plats',
    build: () => FavoritesBloc(
      repository: StubFavoritesRepository(
        favorites: const [
          Favorite(target: restaurantTarget, id: 'fav_r'),
          Favorite(target: dishTarget, id: 'fav_d'),
        ],
      ),
    ),
    act: (bloc) => bloc.add(const FavoritesStarted()),
    expect: () => [
      isA<FavoritesState>().having(
        (s) => s.status,
        'status',
        FavoritesStatus.loading,
      ),
      isA<FavoritesState>()
          .having((s) => s.status, 'status', FavoritesStatus.content)
          .having((s) => s.restaurantIds, 'restaurantIds', {'rest_1'})
          .having((s) => s.dishIds, 'dishIds', {'item_1'})
          .having((s) => s.failure, 'failure', isNull),
    ],
    verify: (bloc) =>
        expect((bloc.repository as StubFavoritesRepository).loadCalls, 1),
  );

  blocTest<FavoritesBloc, FavoritesState>(
    'chargement vide : loading puis contenu sans favori',
    build: () => FavoritesBloc(repository: StubFavoritesRepository()),
    act: (bloc) => bloc.add(const FavoritesStarted()),
    expect: () => [
      isA<FavoritesState>().having(
        (s) => s.status,
        'status',
        FavoritesStatus.loading,
      ),
      isA<FavoritesState>()
          .having((s) => s.status, 'status', FavoritesStatus.content)
          .having((s) => s.restaurantIds, 'restaurantIds', isEmpty)
          .having((s) => s.dishIds, 'dishIds', isEmpty),
    ],
  );

  blocTest<FavoritesBloc, FavoritesState>(
    'refresh après erreur : loading puis contenu, failure effacé',
    build: () {
      final repo = StubFavoritesRepository(loadFailure: const NetworkFailure());
      return FavoritesBloc(repository: repo);
    },
    act: (bloc) async {
      bloc.add(const FavoritesStarted());
      await Future<void>.delayed(const Duration(milliseconds: 10));
      (bloc.repository as StubFavoritesRepository)
        ..loadFailure = null
        ..favorites = const [Favorite(target: dishTarget, id: 'fav_d')];
      bloc.add(const FavoritesRefreshed());
    },
    expect: () => [
      isA<FavoritesState>().having(
        (s) => s.status,
        'status',
        FavoritesStatus.loading,
      ),
      isA<FavoritesState>()
          .having((s) => s.status, 'status', FavoritesStatus.failure)
          .having((s) => s.failure, 'failure', isA<NetworkFailure>()),
      isA<FavoritesState>().having(
        (s) => s.status,
        'status',
        FavoritesStatus.loading,
      ),
      isA<FavoritesState>()
          .having((s) => s.status, 'status', FavoritesStatus.content)
          .having((s) => s.dishIds, 'dishIds', {'item_1'})
          .having((s) => s.failure, 'failure', isNull),
    ],
  );
}
