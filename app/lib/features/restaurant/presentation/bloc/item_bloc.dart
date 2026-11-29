import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/errors.dart';
import '../../domain/entities/restaurant_detail.dart';
import '../../domain/repositories/restaurant_repository.dart';

sealed class ItemEvent extends Equatable {
  const ItemEvent();

  @override
  List<Object?> get props => [];
}

final class ItemOpened extends ItemEvent {
  const ItemOpened(this.itemId, {this.restaurantId});

  final String itemId;
  final String? restaurantId;

  @override
  List<Object?> get props => [itemId, restaurantId];
}

enum ItemStatus { initial, loading, content, failure }

final class ItemState extends Equatable {
  const ItemState({
    this.status = ItemStatus.initial,
    this.detail,
    this.failure,
  });

  final ItemStatus status;
  final ItemDetail? detail;
  final Failure? failure;

  @override
  List<Object?> get props => [status, detail, failure];
}

/// Détail d'un plat : le menu est embarqué dans la fiche restaurant.
class ItemBloc extends Bloc<ItemEvent, ItemState> {
  ItemBloc({required this.repository}) : super(const ItemState()) {
    on<ItemOpened>(_onOpened);
  }

  final RestaurantRepository repository;

  Future<void> _onOpened(ItemOpened event, Emitter<ItemState> emit) async {
    emit(const ItemState(status: ItemStatus.loading));
    final result = await repository.item(
      event.itemId,
      restaurantId: event.restaurantId,
    );
    emit(
      result.when(
        success: (detail) =>
            ItemState(status: ItemStatus.content, detail: detail),
        failure: (failure) =>
            ItemState(status: ItemStatus.failure, failure: failure),
      ),
    );
  }
}
