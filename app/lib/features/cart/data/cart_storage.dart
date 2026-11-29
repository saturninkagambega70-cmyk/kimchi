import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/entities/cart_line.dart';
import '../domain/repositories/cart_storage.dart';

/// Stockage local du panier : SharedPreferences en prod, mémoire en test.
/// Aucune valeur monétaire flottante : les entiers XOF sont sérialisés tels quels.
class SharedPreferencesCartStorage implements CartStorage {
  const SharedPreferencesCartStorage(this._preferences);

  static const key = 'kimchi_cart_lines_v1';

  final SharedPreferences _preferences;

  @override
  Future<List<CartLine>> load() async {
    final raw = _preferences.getString(key);
    if (raw == null || raw.isEmpty) return const <CartLine>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const <CartLine>[];
      final lines = <CartLine>[];
      for (final entry in decoded) {
        if (entry is! Map<String, Object?>) continue;
        final line = CartLine.fromJson(entry);
        if (line != null && line.quantity > 0) lines.add(line);
      }
      return List.unmodifiable(lines);
    } on Object {
      // Stockage corrompu : on repart d'un panier vide, jamais d'un crash.
      return const <CartLine>[];
    }
  }

  @override
  Future<void> save(List<CartLine> lines) async {
    await _preferences.setString(
      key,
      jsonEncode(lines.map((line) => line.toJson()).toList()),
    );
  }
}

/// Implémentation utilisée dans les tests (et si SharedPreferences est absente).
class InMemoryCartStorage implements CartStorage {
  InMemoryCartStorage([List<CartLine> initial = const <CartLine>[]])
    : _lines = List<CartLine>.of(initial);

  List<CartLine> _lines;
  int saveCount = 0;

  @override
  Future<List<CartLine>> load() async => List.unmodifiable(_lines);

  @override
  Future<void> save(List<CartLine> lines) async {
    saveCount++;
    _lines = List<CartLine>.of(lines);
  }
}

/// Stockage qui échoue à l'écriture — verrouille le rollback optimiste.
class FailingCartStorage implements CartStorage {
  const FailingCartStorage([this.initial = const <CartLine>[]]);

  final List<CartLine> initial;

  @override
  Future<List<CartLine>> load() async => List.unmodifiable(initial);

  @override
  Future<void> save(List<CartLine> lines) async {
    throw StateError('write_failed');
  }
}
