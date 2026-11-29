import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/catalog_entities.dart';
import '../../domain/repositories/catalog_repository.dart';
import 'catalog_event.dart';
import 'catalog_state.dart';

/// Catalogue : cache-then-network (F9), pagination et changement de zone.
///
/// Le cache est affiché immédiatement (sans écran de chargement) puis le
/// réseau le remplace. Si le réseau échoue, les données cachées restent
/// affichées avec le `failure` pour permettre un retry honnête.
class CatalogBloc extends Bloc<CatalogEvent, CatalogState> {
  CatalogBloc({required this.repository}) : super(const CatalogState()) {
    on<CatalogStarted>(_onStarted);
    on<CatalogZoneSelected>(_onZoneSelected);
    on<CatalogRefreshed>(_onRefreshed);
    on<CatalogPageRequested>(_onPageRequested);
  }

  final CatalogRepository repository;

  Future<void> _onStarted(
    CatalogStarted event,
    Emitter<CatalogState> emit,
  ) async {
    await _load(emit, zoneId: event.zoneId, page: 1);
  }

  Future<void> _onZoneSelected(
    CatalogZoneSelected event,
    Emitter<CatalogState> emit,
  ) async {
    await _load(emit, zoneId: event.zoneId, page: 1);
  }

  Future<void> _onRefreshed(
    CatalogRefreshed event,
    Emitter<CatalogState> emit,
  ) async {
    await _load(emit, zoneId: state.zoneId, page: state.page);
  }

  Future<void> _onPageRequested(
    CatalogPageRequested event,
    Emitter<CatalogState> emit,
  ) async {
    if (event.page < 1) return;
    await _load(emit, zoneId: state.zoneId, page: event.page);
  }

  Future<void> _load(
    Emitter<CatalogState> emit, {
    required String zoneId,
    required int page,
  }) async {
    const limit = 20;
    final cached = await repository.cachedRestaurants(
      zoneId: zoneId,
      page: page,
      limit: limit,
    );
    if (cached != null) {
      final cachedItems = await repository.menuItems(
        cached.items.map((r) => r.id).toList(),
      );
      // Pas d'écran de chargement quand un cache est disponible (F9).
      emit(
        state.copyWith(
          status: CatalogStatus.content,
          zoneId: zoneId,
          restaurants: cached.items,
          items: cachedItems.valueOrNull ?? const <MenuItem>[],
          page: cached.page,
          limit: cached.limit,
          total: cached.total,
          fromCache: true,
          clearFailure: true,
        ),
      );
    } else {
      emit(
        state.copyWith(
          status: CatalogStatus.loading,
          zoneId: zoneId,
          page: page,
          clearFailure: true,
        ),
      );
    }

    // Zones et restaurants sont indépendants : un échec des zones ne bloque
    // pas la liste (F7 — dégradation gracieuse).
    final zonesResult = await repository.zones();
    final zones = zonesResult.valueOrNull;
    if (zones != null) {
      emit(state.copyWith(zones: zones));
    }

    final result = await repository.restaurants(
      zoneId: zoneId,
      page: page,
      limit: limit,
    );
    await result.when(
      success: (pageResult) async {
        final menuResult = await repository.menuItems(
          pageResult.items.map((r) => r.id).toList(),
        );
        if (!emit.isDone) {
          emit(
            state.copyWith(
              status: CatalogStatus.content,
              zoneId: zoneId,
              restaurants: pageResult.items,
              items: menuResult.valueOrNull ?? const <MenuItem>[],
              page: pageResult.page,
              limit: pageResult.limit,
              total: pageResult.total,
              fromCache: false,
              clearFailure: true,
            ),
          );
        }
      },
      failure: (failure) {
        if (!emit.isDone) {
          // Le cache reste visible ; le failure déclenche la bannière retry.
          emit(
            state.copyWith(
              status: CatalogStatus.failure,
              fromCache: cached != null,
              failure: failure,
            ),
          );
        }
      },
    );
  }
}
