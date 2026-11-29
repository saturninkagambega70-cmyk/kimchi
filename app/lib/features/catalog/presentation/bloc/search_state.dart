import 'package:equatable/equatable.dart';

import '../../../../core/error/errors.dart';
import '../../domain/entities/catalog_entities.dart';

enum SearchStatus { initial, loading, content, empty, failure }

final class SearchState extends Equatable {
  const SearchState({
    this.status = SearchStatus.initial,
    this.query = '',
    this.zoneId = 'ouaga-2000',
    this.restaurants = const <Restaurant>[],
    this.items = const <MenuItem>[],
    this.failure,
  });

  final SearchStatus status;
  final String query;
  final String zoneId;
  final List<Restaurant> restaurants;
  final List<MenuItem> items;
  final Failure? failure;

  SearchState copyWith({
    SearchStatus? status,
    String? query,
    String? zoneId,
    List<Restaurant>? restaurants,
    List<MenuItem>? items,
    Failure? failure,
    bool clearFailure = false,
  }) => SearchState(
    status: status ?? this.status,
    query: query ?? this.query,
    zoneId: zoneId ?? this.zoneId,
    restaurants: restaurants ?? this.restaurants,
    items: items ?? this.items,
    failure: clearFailure ? null : (failure ?? this.failure),
  );

  @override
  List<Object?> get props => [
    status,
    query,
    zoneId,
    restaurants,
    items,
    failure,
  ];
}
