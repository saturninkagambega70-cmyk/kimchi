import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/errors.dart';
import '../../domain/entities/favorite.dart';
import '../../domain/repositories/favorites_repository.dart';

sealed class FavoritesEvent extends Equatable {
  const FavoritesEvent();

  @override
  List<Object?> get props => [];
}

final class FavoritesStarted extends FavoritesEvent {
  const FavoritesStarted();
}

final class FavoritesRefreshed extends FavoritesEvent {
  const FavoritesRefreshed();
}

final class FavoriteToggled extends FavoritesEvent {
  const FavoriteToggled(this.target);

  final FavoriteTarget target;

  @override
  List<Object?> get props => [target];
}

enum FavoritesStatus { initial, loading, content, failure }

final class FavoritesState extends Equatable {
  const FavoritesState({
    this.status = FavoritesStatus.initial,
    this.restaurantIds = const <String>{},
    this.dishIds = const <String>{},
    this.failure,
    this.pendingKeys = const <String>{},
    this.failedKey,
  });

  final FavoritesStatus status;
  final Set<String> restaurantIds;
  final Set<String> dishIds;
  final Failure? failure;
  final Set<String> pendingKeys;

  /// Clé du dernier toggle refusé : les boutons cœur l'écoutent pour afficher
  /// un SnackBar au bon endroit (et seulement pour leur propre cible).
  final String? failedKey;

  bool isRestaurantFavorite(String id) => restaurantIds.contains(id);

  bool isDishFavorite(String id) => dishIds.contains(id);

  bool isPending(String key) => pendingKeys.contains(key);

  FavoritesState copyWith({
    FavoritesStatus? status,
    Set<String>? restaurantIds,
    Set<String>? dishIds,
    Failure? failure,
    bool clearFailure = false,
    Set<String>? pendingKeys,
    String? failedKey,
    bool clearFailedKey = false,
  }) {
    return FavoritesState(
      status: status ?? this.status,
      restaurantIds: restaurantIds ?? this.restaurantIds,
      dishIds: dishIds ?? this.dishIds,
      failure: clearFailure ? null : failure ?? this.failure,
      pendingKeys: pendingKeys ?? this.pendingKeys,
      failedKey: clearFailedKey ? null : failedKey ?? this.failedKey,
    );
  }

  @override
  List<Object?> get props => [
    status,
    restaurantIds,
    dishIds,
    failure,
    pendingKeys,
    failedKey,
  ];
}

/// Transformer délibéré : les toggles sont traités les uns après les autres.
/// Le state optimiste est émis dès le handler, la requête n'est pas concurrentée.
EventTransformer<T> sequential<T>() =>
    (events, mapper) => events.asyncExpand(mapper);

class FavoritesBloc extends Bloc<FavoritesEvent, FavoritesState> {
  FavoritesBloc({required this.repository}) : super(const FavoritesState()) {
    on<FavoritesStarted>(_onStarted);
    on<FavoritesRefreshed>(_onRefreshed);
    on<FavoriteToggled>(_onToggled, transformer: sequential<FavoriteToggled>());
  }

  final FavoritesRepository repository;

  Future<void> _onStarted(
    FavoritesStarted event,
    Emitter<FavoritesState> emit,
  ) async {
    emit(state.copyWith(status: FavoritesStatus.loading, clearFailure: true));
    await _load(emit);
  }

  Future<void> _onRefreshed(
    FavoritesRefreshed event,
    Emitter<FavoritesState> emit,
  ) async {
    emit(state.copyWith(status: FavoritesStatus.loading, clearFailure: true));
    await _load(emit);
  }

  Future<void> _load(Emitter<FavoritesState> emit) async {
    final result = await repository.load();
    if (isClosed) return;
    result.when(
      success: (favorites) {
        final restaurantIds = <String>{};
        final dishIds = <String>{};
        for (final favorite in favorites) {
          final target = favorite.target;
          if (target.restaurantId != null) {
            restaurantIds.add(target.restaurantId!);
          } else if (target.menuItemId != null) {
            dishIds.add(target.menuItemId!);
          }
        }
        emit(
          FavoritesState(
            status: FavoritesStatus.content,
            restaurantIds: restaurantIds,
            dishIds: dishIds,
            pendingKeys: state.pendingKeys,
          ),
        );
      },
      failure: (failure) => emit(
        state.copyWith(
          status: state.restaurantIds.isEmpty && state.dishIds.isEmpty
              ? FavoritesStatus.failure
              : FavoritesStatus.content,
          failure: failure,
        ),
      ),
    );
  }

  Future<void> _onToggled(
    FavoriteToggled event,
    Emitter<FavoritesState> emit,
  ) async {
    final key = event.target.key;
    // Un double tap pendant la requête ne doit pas déclencher un second appel.
    if (state.isPending(key)) return;

    final before = state;
    final wasFavorite = event.target.restaurantId != null
        ? before.isRestaurantFavorite(event.target.restaurantId!)
        : before.isDishFavorite(event.target.menuItemId ?? '');

    final restaurants = Set<String>.from(before.restaurantIds);
    final dishes = Set<String>.from(before.dishIds);
    _setTarget(restaurants, dishes, event.target, !wasFavorite);
    emit(
      before.copyWith(
        restaurantIds: restaurants,
        dishIds: dishes,
        pendingKeys: <String>{...before.pendingKeys, key},
        clearFailedKey: true,
      ),
    );

    if (wasFavorite) {
      final result = await repository.remove(event.target);
      if (isClosed) return;
      _completeToggle(
        emit,
        before: before,
        key: key,
        confirmedTarget: event.target,
        present: false,
        failure: result.failureOrNull,
      );
      return;
    }

    final result = await repository.add(event.target);
    if (isClosed) return;
    // Le serveur fait foi : POST renvoie le favori créé.
    final confirmedTarget = result.valueOrNull?.target ?? event.target;
    _completeToggle(
      emit,
      before: before,
      key: key,
      confirmedTarget: confirmedTarget,
      present: true,
      failure: result.failureOrNull,
    );
  }

  void _completeToggle(
    Emitter<FavoritesState> emit, {
    required FavoritesState before,
    required String key,
    required FavoriteTarget confirmedTarget,
    required bool present,
    required Failure? failure,
  }) {
    if (failure != null) {
      // Rollback exact de l'état avant l'optimisme, pending nettoyé et
      // erreur conservée pour le bandeau retry de l'écran.
      emit(
        before.copyWith(
          restaurantIds: Set<String>.from(before.restaurantIds),
          dishIds: Set<String>.from(before.dishIds),
          pendingKeys: <String>{...before.pendingKeys}..remove(key),
          failure: failure,
          failedKey: key,
        ),
      );
      return;
    }

    final current = state;
    final syncedRestaurants = Set<String>.from(current.restaurantIds);
    final syncedDishes = Set<String>.from(current.dishIds);
    _setTarget(syncedRestaurants, syncedDishes, confirmedTarget, present);
    emit(
      current.copyWith(
        status: FavoritesStatus.content,
        restaurantIds: syncedRestaurants,
        dishIds: syncedDishes,
        clearFailure: true,
        pendingKeys: <String>{...current.pendingKeys}..remove(key),
        clearFailedKey: true,
      ),
    );
  }

  static void _setTarget(
    Set<String> restaurants,
    Set<String> dishes,
    FavoriteTarget target,
    bool present,
  ) {
    final restaurantId = target.restaurantId;
    final menuItemId = target.menuItemId;
    if (restaurantId != null) {
      present
          ? restaurants.add(restaurantId)
          : restaurants.remove(restaurantId);
      return;
    }
    if (menuItemId != null) {
      present ? dishes.add(menuItemId) : dishes.remove(menuItemId);
    }
  }
}
