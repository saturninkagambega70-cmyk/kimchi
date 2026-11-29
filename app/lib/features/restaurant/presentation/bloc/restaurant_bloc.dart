import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/errors.dart';
import '../../domain/entities/restaurant_detail.dart';
import '../../domain/repositories/restaurant_repository.dart';

sealed class RestaurantEvent extends Equatable {
  const RestaurantEvent();

  @override
  List<Object?> get props => [];
}

final class RestaurantOpened extends RestaurantEvent {
  const RestaurantOpened(this.restaurantId);

  final String restaurantId;

  @override
  List<Object?> get props => [restaurantId];
}

final class MenuCategorySelected extends RestaurantEvent {
  const MenuCategorySelected(this.categoryId);

  /// `null` réaffiche toutes les catégories.
  final String? categoryId;

  @override
  List<Object?> get props => [categoryId];
}

final class RestaurantRefreshed extends RestaurantEvent {
  const RestaurantRefreshed();
}

enum RestaurantStatus { initial, loading, content, failure }

final class RestaurantState extends Equatable {
  const RestaurantState({
    this.status = RestaurantStatus.initial,
    this.detail,
    this.activeCategoryId,
    this.failure,
  });

  final RestaurantStatus status;
  final RestaurantDetail? detail;
  final String? activeCategoryId;
  final Failure? failure;

  RestaurantState copyWith({
    RestaurantStatus? status,
    RestaurantDetail? detail,
    String? activeCategoryId,
    bool clearCategory = false,
    Failure? failure,
    bool clearFailure = false,
  }) => RestaurantState(
    status: status ?? this.status,
    detail: detail ?? this.detail,
    activeCategoryId: clearCategory
        ? null
        : (activeCategoryId ?? this.activeCategoryId),
    failure: clearFailure ? null : (failure ?? this.failure),
  );

  @override
  List<Object?> get props => [status, detail, activeCategoryId, failure];
}

/// Fiche restaurant : `GET /restaurants/:id` (menu inclus) + catégorie active.
class RestaurantBloc extends Bloc<RestaurantEvent, RestaurantState> {
  RestaurantBloc({required this.repository}) : super(const RestaurantState()) {
    on<RestaurantOpened>(_onOpened);
    on<MenuCategorySelected>(_onCategorySelected);
    on<RestaurantRefreshed>(_onRefreshed);
  }

  final RestaurantRepository repository;

  /// Dernier ID demandé : le bouton « Réessayer » doit refaire la même
  /// requête même quand le premier chargement a échoué (state sans détail).
  String? _lastRequestedId;

  Future<void> _onOpened(
    RestaurantOpened event,
    Emitter<RestaurantState> emit,
  ) async {
    await _load(emit, id: event.restaurantId);
  }

  Future<void> _onRefreshed(
    RestaurantRefreshed event,
    Emitter<RestaurantState> emit,
  ) async {
    final id = _lastRequestedId;
    if (id != null) await _load(emit, id: id);
  }

  Future<void> _load(
    Emitter<RestaurantState> emit, {
    required String id,
  }) async {
    _lastRequestedId = id;
    emit(
      state.copyWith(
        status: RestaurantStatus.loading,
        clearFailure: true,
        clearCategory: true,
      ),
    );
    final result = await repository.detail(id);
    emit(
      result.when(
        success: (detail) => RestaurantState(
          status: RestaurantStatus.content,
          detail: detail,
          activeCategoryId: detail.categories.isEmpty
              ? null
              : detail.categories.first.id,
        ),
        failure: (failure) =>
            RestaurantState(status: RestaurantStatus.failure, failure: failure),
      ),
    );
  }

  void _onCategorySelected(
    MenuCategorySelected event,
    Emitter<RestaurantState> emit,
  ) {
    emit(
      state.copyWith(
        activeCategoryId: event.categoryId,
        clearCategory: event.categoryId == null,
      ),
    );
  }
}
