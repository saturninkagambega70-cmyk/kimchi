import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/catalog_entities.dart';
import '../../domain/repositories/catalog_repository.dart';
import 'debounce.dart';
import 'search_event.dart';
import 'search_state.dart';

/// Recherche zone-scoped : restaurants par `q` côté API + items des menus
/// déjà chargés. Le debounce évite une requête par frappe clavier.
class SearchBloc extends Bloc<SearchEvent, SearchState> {
  SearchBloc({required this.repository}) : super(const SearchState()) {
    on<SearchStarted>(_onStarted);
    on<SearchZoneSelected>(_onZoneSelected);
    on<SearchChanged>(
      _onChanged,
      transformer: debounce(const Duration(milliseconds: 300)),
    );
    on<SearchRefreshed>(_onRefreshed);
  }

  final CatalogRepository repository;

  Future<void> _onStarted(
    SearchStarted event,
    Emitter<SearchState> emit,
  ) async {
    await _search(emit, zoneId: event.zoneId, query: '');
  }

  Future<void> _onZoneSelected(
    SearchZoneSelected event,
    Emitter<SearchState> emit,
  ) async {
    await _search(emit, zoneId: event.zoneId, query: state.query);
  }

  Future<void> _onChanged(
    SearchChanged event,
    Emitter<SearchState> emit,
  ) async {
    final query = event.query.trim();
    if (query == state.query) {
      // Champ vidé : on réaffiche la liste de proximité.
      if (query.isEmpty) await _search(emit, zoneId: state.zoneId, query: '');
      return;
    }
    await _search(emit, zoneId: state.zoneId, query: query);
  }

  Future<void> _onRefreshed(
    SearchRefreshed event,
    Emitter<SearchState> emit,
  ) async {
    await _search(emit, zoneId: state.zoneId, query: state.query);
  }

  Future<void> _search(
    Emitter<SearchState> emit, {
    required String zoneId,
    required String query,
  }) async {
    emit(
      state.copyWith(
        status: SearchStatus.loading,
        zoneId: zoneId,
        query: query,
        clearFailure: true,
      ),
    );
    final result = await repository.restaurants(
      zoneId: zoneId,
      query: query.isEmpty ? null : query,
      page: 1,
      limit: 50,
    );
    await result.when(
      success: (page) async {
        final lower = query.toLowerCase();
        final itemsResult = await repository.menuItems(
          page.items.map((r) => r.id).toList(),
        );
        final items = (itemsResult.valueOrNull ?? const <MenuItem>[])
            .where(
              (item) =>
                  lower.isEmpty ||
                  item.name.toLowerCase().contains(lower) ||
                  item.description.toLowerCase().contains(lower),
            )
            .toList();
        if (emit.isDone) return;
        final isEmpty = page.items.isEmpty && items.isEmpty && query.isNotEmpty;
        emit(
          state.copyWith(
            status: isEmpty ? SearchStatus.empty : SearchStatus.content,
            zoneId: zoneId,
            query: query,
            restaurants: page.items,
            items: items,
            clearFailure: true,
          ),
        );
      },
      failure: (failure) {
        if (emit.isDone) return;
        emit(state.copyWith(status: SearchStatus.failure, failure: failure));
      },
    );
  }
}
