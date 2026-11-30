import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/errors.dart';
import '../../domain/entities/restaurant_menu.dart';
import '../../domain/repositories/restaurant_space_repository.dart';
import 'restaurant_menu_event.dart';
import 'restaurant_menu_state.dart';

export 'restaurant_menu_event.dart';
export 'restaurant_menu_state.dart';

/// Menu du restaurant : chargement + CRUD via l'espace restaurant.
/// Le `restaurantId` est celui du compte (JWT), jamais une valeur saisie :
/// l'API applique `assertRestaurantAccess` et renvoie 404 sur autrui.
class RestaurantMenuBloc
    extends Bloc<RestaurantMenuEvent, RestaurantMenuState> {
  RestaurantMenuBloc({required this.repository, this.restaurantId})
    : _restaurantId = restaurantId,
      super(const RestaurantMenuState()) {
    on<RestaurantMenuStarted>(_onStarted);
    on<RestaurantMenuRefreshed>(_onRefreshed);
    on<MenuCategoryCreated>(_onCategoryCreated);
    on<MenuItemCreated>(_onItemCreated);
    on<MenuItemUpdated>(_onItemUpdated);
    on<MenuItemDeleted>(_onItemDeleted);
  }

  final RestaurantSpaceRepository repository;

  /// Identifiant du restaurant attaché au compte, fourni à la construction.
  final String? restaurantId;

  String? _restaurantId;

  static const _missingRestaurant = ServerFailure(
    'restaurant_id_missing',
    code: 'restaurant_id_missing',
  );

  Future<void> _onStarted(
    RestaurantMenuStarted event,
    Emitter<RestaurantMenuState> emit,
  ) async {
    _restaurantId = event.restaurantId;
    await _load(emit);
  }

  Future<void> _onRefreshed(
    RestaurantMenuRefreshed event,
    Emitter<RestaurantMenuState> emit,
  ) async {
    await _load(emit);
  }

  Future<void> _load(Emitter<RestaurantMenuState> emit) async {
    final id = _restaurantId;
    if (id == null || id.isEmpty) {
      emit(
        state.copyWith(
          status: RestaurantMenuStatus.failure,
          failure: _missingRestaurant,
        ),
      );
      return;
    }
    emit(
      state.copyWith(status: RestaurantMenuStatus.loading, clearFailure: true),
    );
    final results = await Future.wait([
      repository.categories(id),
      repository.items(id),
    ]);
    if (isClosed) return;
    final categories = results[0];
    final items = results[1];
    final failure = categories.failureOrNull ?? items.failureOrNull;
    emit(
      state.copyWith(
        status: failure == null
            ? RestaurantMenuStatus.content
            : (state.items.isEmpty && state.categories.isEmpty
                  ? RestaurantMenuStatus.failure
                  : RestaurantMenuStatus.content),
        categories: switch (categories) {
          Success<List<MenuCategory>, Failure>(:final value) => value,
          _ => state.categories,
        },
        items: switch (items) {
          Success<List<MenuItem>, Failure>(:final value) => value,
          _ => state.items,
        },
        failure: failure,
        pending: false,
      ),
    );
  }

  Future<void> _onCategoryCreated(
    MenuCategoryCreated event,
    Emitter<RestaurantMenuState> emit,
  ) async {
    final id = _restaurantId;
    if (id == null || id.isEmpty) {
      emit(state.copyWith(failure: _missingRestaurant));
      return;
    }
    emit(state.copyWith(pending: true, clearFailure: true));
    final result = await repository.createCategory(id, event.name);
    if (isClosed) return;
    switch (result) {
      case Success<MenuCategory, Failure>(:final value):
        emit(
          state.copyWith(
            categories: [...state.categories, value],
            pending: false,
          ),
        );
      case FailureResult<MenuCategory, Failure>(:final failure):
        emit(state.copyWith(failure: failure, pending: false));
    }
  }

  Future<void> _onItemCreated(
    MenuItemCreated event,
    Emitter<RestaurantMenuState> emit,
  ) async {
    final id = _restaurantId;
    if (id == null || id.isEmpty) {
      emit(state.copyWith(failure: _missingRestaurant));
      return;
    }
    emit(state.copyWith(pending: true, clearFailure: true));
    final result = await repository.createItem(id, event.input);
    if (isClosed) return;
    switch (result) {
      case Success<MenuItem, Failure>(:final value):
        emit(state.copyWith(items: [...state.items, value], pending: false));
      case FailureResult<MenuItem, Failure>(:final failure):
        emit(state.copyWith(failure: failure, pending: false));
    }
  }

  Future<void> _onItemUpdated(
    MenuItemUpdated event,
    Emitter<RestaurantMenuState> emit,
  ) async {
    final id = _restaurantId;
    if (id == null || id.isEmpty) {
      emit(state.copyWith(failure: _missingRestaurant));
      return;
    }
    final previous = state.items;
    emit(
      state.copyWith(
        items: [
          for (final item in previous)
            if (item.id == event.itemId)
              _applyPatch(item, event.patch)
            else
              item,
        ],
        pending: true,
        clearFailure: true,
      ),
    );
    final result = await repository.updateItem(id, event.itemId, event.patch);
    if (isClosed) return;
    switch (result) {
      case Success<MenuItem, Failure>(:final value):
        emit(
          state.copyWith(
            items: [
              for (final item in state.items)
                if (item.id == event.itemId) value else item,
            ],
            pending: false,
          ),
        );
      case FailureResult<MenuItem, Failure>(:final failure):
        emit(state.copyWith(items: previous, failure: failure, pending: false));
    }
  }

  Future<void> _onItemDeleted(
    MenuItemDeleted event,
    Emitter<RestaurantMenuState> emit,
  ) async {
    final id = _restaurantId;
    if (id == null || id.isEmpty) {
      emit(state.copyWith(failure: _missingRestaurant));
      return;
    }
    final previous = state.items;
    emit(
      state.copyWith(
        items: previous.where((item) => item.id != event.itemId).toList(),
        pending: true,
        clearFailure: true,
      ),
    );
    final result = await repository.deleteItem(id, event.itemId);
    if (isClosed) return;
    switch (result) {
      case Success<void, Failure>():
        emit(state.copyWith(pending: false));
      case FailureResult<void, Failure>(:final failure):
        emit(state.copyWith(items: previous, failure: failure, pending: false));
    }
  }

  /// Miroir local du patch pour un retour visuel immédiat ; la valeur
  /// définitive reste celle renvoyée par l'API après le PATCH.
  MenuItem _applyPatch(MenuItem item, Map<String, dynamic> patch) =>
      item.copyWith(
        categoryId: patch['categoryId']?.toString(),
        name: patch['name']?.toString(),
        priceXof: patch['priceXof'] is num
            ? (patch['priceXof'] as num).toInt()
            : null,
        description: patch.containsKey('description')
            ? patch['description']?.toString()
            : null,
        photo: patch.containsKey('photo') ? patch['photo']?.toString() : null,
        available: patch['available'] is bool
            ? patch['available'] as bool
            : null,
        clearDescription:
            patch.containsKey('description') && patch['description'] == null,
        clearPhoto: patch.containsKey('photo') && patch['photo'] == null,
      );
}
