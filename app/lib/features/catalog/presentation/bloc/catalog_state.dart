import 'package:equatable/equatable.dart';

import '../../../../core/error/errors.dart';
import '../../domain/entities/catalog_entities.dart';

enum CatalogStatus { initial, loading, content, failure }

final class CatalogState extends Equatable {
  const CatalogState({
    this.status = CatalogStatus.initial,
    this.zoneId = 'ouaga-2000',
    this.zones = const <Zone>[],
    this.restaurants = const <Restaurant>[],
    this.items = const <MenuItem>[],
    this.page = 1,
    this.limit = 20,
    this.total = 0,
    this.fromCache = false,
    this.failure,
  });

  final CatalogStatus status;
  final String zoneId;
  final List<Zone> zones;
  final List<Restaurant> restaurants;
  final List<MenuItem> items;
  final int page;
  final int limit;
  final int total;
  final bool fromCache;
  final Failure? failure;

  bool get isEmpty => status == CatalogStatus.content && restaurants.isEmpty;

  CatalogState copyWith({
    CatalogStatus? status,
    String? zoneId,
    List<Zone>? zones,
    List<Restaurant>? restaurants,
    List<MenuItem>? items,
    int? page,
    int? limit,
    int? total,
    bool? fromCache,
    Failure? failure,
    bool clearFailure = false,
  }) {
    return CatalogState(
      status: status ?? this.status,
      zoneId: zoneId ?? this.zoneId,
      zones: zones ?? this.zones,
      restaurants: restaurants ?? this.restaurants,
      items: items ?? this.items,
      page: page ?? this.page,
      limit: limit ?? this.limit,
      total: total ?? this.total,
      fromCache: fromCache ?? this.fromCache,
      failure: clearFailure ? null : (failure ?? this.failure),
    );
  }

  @override
  List<Object?> get props => [
    status,
    zoneId,
    zones,
    restaurants,
    items,
    page,
    limit,
    total,
    fromCache,
    failure,
  ];
}
