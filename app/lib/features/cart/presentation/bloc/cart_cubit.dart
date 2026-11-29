import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/cart_line.dart';
import '../../domain/repositories/cart_storage.dart';

enum CartStatus { ready, error }

/// État du panier — dérivé des lignes, aucun montant flottant.
final class CartState extends Equatable {
  const CartState({
    this.lines = const <CartLine>[],
    this.activeRestaurantId,
    this.status = CartStatus.ready,
    this.error,
  });

  final List<CartLine> lines;
  final String? activeRestaurantId;
  final CartStatus status;
  final String? error;

  List<String> get restaurantIds {
    final ids = <String>[];
    for (final line in lines) {
      if (!ids.contains(line.restaurantId)) ids.add(line.restaurantId);
    }
    return List.unmodifiable(ids);
  }

  List<CartLine> linesByRestaurant(String restaurantId) => List.unmodifiable(
    lines.where((line) => line.restaurantId == restaurantId),
  );

  int subtotalXofByRestaurant(String restaurantId) => lines
      .where((line) => line.restaurantId == restaurantId)
      .fold(0, (sum, line) => sum + line.totalXof);

  int countByRestaurant(String restaurantId) => lines
      .where((line) => line.restaurantId == restaurantId)
      .fold(0, (sum, line) => sum + line.quantity);

  int get itemCount => lines.fold(0, (sum, line) => sum + line.quantity);
  int get subtotalXof => lines.fold(0, (sum, line) => sum + line.totalXof);
  bool get isEmpty => lines.isEmpty;
  bool get isNotEmpty => !isEmpty;

  CartState copyWith({
    List<CartLine>? lines,
    String? activeRestaurantId,
    bool clearActiveRestaurant = false,
    CartStatus? status,
    String? error,
    bool clearError = false,
  }) {
    return CartState(
      lines: lines ?? this.lines,
      activeRestaurantId: clearActiveRestaurant
          ? null
          : (activeRestaurantId ?? this.activeRestaurantId),
      status: status ?? this.status,
      error: clearError ? null : (error ?? this.error),
    );
  }

  @override
  List<Object?> get props => [lines, activeRestaurantId, status, error];
}

/// Panier optimiste : l'UI est mise à jour avant la persistance, puis on
/// restaure l'état précédent si l'écriture locale échoue (rollback).
///
/// Ajouter un plat d'un autre restaurant ne vide pas le panier : les groupes
/// restent dérivés des lignes (règle multi-restos de l'app).
class CartCubit extends Cubit<CartState> {
  CartCubit({required this.storage, CartState? initialState})
    : super(initialState ?? const CartState());

  final CartStorage storage;

  /// Restaure les lignes persistées au démarrage de l'app.
  Future<void> load() async {
    try {
      final lines = await storage.load();
      if (!isClosed) {
        emit(
          state.copyWith(
            lines: List.unmodifiable(lines),
            status: CartStatus.ready,
            clearError: true,
          ),
        );
      }
    } on Object {
      if (!isClosed) {
        emit(state.copyWith(status: CartStatus.error, error: 'cache_error'));
      }
    }
  }

  /// Change le restaurant « actif » sans toucher aux groupes déjà présents.
  void changeRestaurant(String restaurantId) {
    _commit(
      state.copyWith(
        activeRestaurantId: restaurantId,
        clearError: true,
        status: CartStatus.ready,
      ),
    );
  }

  /// Ajoute (ou fusionne) une ligne. L'optimisme est ici local : l'état est
  /// émis immédiatement, la persistance suit.
  void add(CartLine line) {
    if (line.quantity < 1 || line.priceXof < 0) return;
    final lines = List<CartLine>.of(state.lines);
    final index = lines.indexWhere((l) => l.itemId == line.itemId);
    final note = _cleanNote(line.note);
    if (index >= 0) {
      final current = lines[index];
      lines[index] = current.copyWith(
        quantity: current.quantity + line.quantity,
        note: note ?? current.note,
        clearNote: line.note == null,
      );
    } else {
      lines.add(line.copyWith(note: note));
    }
    _commit(
      state.copyWith(
        lines: List.unmodifiable(lines),
        activeRestaurantId: line.restaurantId,
        status: CartStatus.ready,
        clearError: true,
      ),
    );
  }

  void setQuantity(String itemId, int quantity) {
    final lines = List<CartLine>.of(state.lines);
    final index = lines.indexWhere((line) => line.itemId == itemId);
    if (index < 0) return;
    if (quantity < 1) {
      lines.removeAt(index);
    } else {
      lines[index] = lines[index].copyWith(quantity: quantity);
    }
    _commit(
      state.copyWith(
        lines: List.unmodifiable(lines),
        status: CartStatus.ready,
        clearError: true,
      ),
    );
  }

  void remove(String itemId) => setQuantity(itemId, 0);

  void setNote(String itemId, String? note) {
    final lines = List<CartLine>.of(state.lines);
    final index = lines.indexWhere((line) => line.itemId == itemId);
    if (index < 0) return;
    final cleaned = _cleanNote(note);
    lines[index] = lines[index].copyWith(
      note: cleaned,
      clearNote: cleaned == null,
    );
    _commit(
      state.copyWith(
        lines: List.unmodifiable(lines),
        status: CartStatus.ready,
        clearError: true,
      ),
    );
  }

  /// Vidage après commande réussie (ou geste explicite de l'utilisateur).
  void clear() {
    _commit(const CartState());
  }

  Future<void> _commit(CartState next) async {
    final previous = state;
    emit(next);
    try {
      await storage.save(next.lines);
    } on Object {
      if (!isClosed) {
        emit(
          previous.copyWith(
            status: CartStatus.error,
            error: 'cart_persist_failed',
          ),
        );
      }
    }
  }

  String? _cleanNote(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed.length > 200 ? trimmed.substring(0, 200) : trimmed;
  }
}
