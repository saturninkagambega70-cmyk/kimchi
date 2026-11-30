import 'package:equatable/equatable.dart';

import '../../../../core/error/errors.dart';
import '../../domain/entities/restaurant_menu.dart';

enum RestaurantMenuStatus { initial, loading, content, failure }

final class RestaurantMenuState extends Equatable {
  const RestaurantMenuState({
    this.status = RestaurantMenuStatus.initial,
    this.categories = const <MenuCategory>[],
    this.items = const <MenuItem>[],
    this.failure,
    this.pending = false,
  });

  final RestaurantMenuStatus status;
  final List<MenuCategory> categories;
  final List<MenuItem> items;
  final Failure? failure;
  final bool pending;

  bool get isEmpty => status == RestaurantMenuStatus.content && items.isEmpty;

  RestaurantMenuState copyWith({
    RestaurantMenuStatus? status,
    List<MenuCategory>? categories,
    List<MenuItem>? items,
    Failure? failure,
    bool? pending,
    bool clearFailure = false,
  }) => RestaurantMenuState(
    status: status ?? this.status,
    categories: categories ?? this.categories,
    items: items ?? this.items,
    failure: clearFailure ? null : failure ?? this.failure,
    pending: pending ?? this.pending,
  );

  @override
  List<Object?> get props => [status, categories, items, failure, pending];
}
