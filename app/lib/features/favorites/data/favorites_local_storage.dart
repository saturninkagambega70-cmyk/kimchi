import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/error/errors.dart';
import '../domain/entities/favorite.dart';

/// Persistance des favoris des invités (pas de compte → pas d'API).
abstract interface class FavoritesLocalStorage {
  Future<List<Favorite>> load();

  Future<Favorite> add(FavoriteTarget target);

  Future<void> remove(FavoriteTarget target);
}

/// Format : liste JSON de clés `r:<id>` / `d:<id>` sous `kimchi_favorites`.
class SharedPreferencesFavoritesStorage implements FavoritesLocalStorage {
  SharedPreferencesFavoritesStorage(this._preferences);

  final SharedPreferences _preferences;

  static const storageKey = 'kimchi_favorites';

  @override
  Future<List<Favorite>> load() async {
    try {
      final keys = _readKeys();
      return keys.map(_favoriteFromKey).toList();
    } on Object {
      throw const CacheFailure(message: 'cache_error', code: 'favorites_read');
    }
  }

  @override
  Future<Favorite> add(FavoriteTarget target) async {
    final keys = _readKeys().toSet()..add(target.key);
    await _writeKeys(keys);
    return _favoriteFromKey(target.key);
  }

  @override
  Future<void> remove(FavoriteTarget target) async {
    final keys = _readKeys().toSet()..remove(target.key);
    await _writeKeys(keys);
  }

  List<String> _readKeys() {
    final raw = _preferences.getString(storageKey);
    if (raw == null || raw.isEmpty) return const <String>[];
    final decoded = jsonDecode(raw);
    if (decoded is! List) {
      throw const FormatException('Favoris locaux invalides');
    }
    return decoded.map((value) => value.toString()).where(_isValidKey).toList();
  }

  Future<void> _writeKeys(Iterable<String> keys) async {
    try {
      await _preferences.setString(storageKey, jsonEncode(keys.toList()));
    } on Object {
      throw const CacheFailure(message: 'cache_error', code: 'favorites_write');
    }
  }
}

/// Stockage en mémoire pour les tests (aucun plugin natif).
class InMemoryFavoritesStorage implements FavoritesLocalStorage {
  final Set<String> _keys = <String>{};

  @override
  Future<List<Favorite>> load() async =>
      _keys.map(_favoriteFromKey).toList(growable: false);

  @override
  Future<Favorite> add(FavoriteTarget target) async {
    _keys.add(target.key);
    return _favoriteFromKey(target.key);
  }

  @override
  Future<void> remove(FavoriteTarget target) async {
    _keys.remove(target.key);
  }
}

bool _isValidKey(String key) =>
    (key.startsWith('r:') || key.startsWith('d:')) && key.length > 2;

Favorite _favoriteFromKey(String key) {
  if (!_isValidKey(key)) {
    throw const FormatException('Clé de favori invalide');
  }
  final target = key.startsWith('r:')
      ? FavoriteTarget.restaurant(key.substring(2))
      : FavoriteTarget.dish(key.substring(2));
  return Favorite(target: target, id: key);
}
