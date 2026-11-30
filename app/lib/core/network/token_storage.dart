import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Couple de tokens tel que renvoyé par l'API (`tokens`).
class TokenPair extends Equatable {
  const TokenPair({
    required this.accessToken,
    required this.refreshToken,
    this.accessExpiresIn = '15m',
  });

  final String accessToken;
  final String refreshToken;
  final String accessExpiresIn;

  TokenPair copyWith({
    String? accessToken,
    String? refreshToken,
    String? accessExpiresIn,
  }) {
    return TokenPair(
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
      accessExpiresIn: accessExpiresIn ?? this.accessExpiresIn,
    );
  }

  @override
  List<Object?> get props => [accessToken, refreshToken, accessExpiresIn];
}

/// Contrat de persistance des secrets. Les implémentations ne lèvent jamais
/// `CacheFailure` pour un simple manque de plateforme : elles basculent en
/// mémoire (voir [SecureTokenStorage]) plutôt que de stocker en clair.
abstract class TokenStorage {
  Future<TokenPair?> readTokens();
  Future<String?> readAccessToken();
  Future<String?> readRefreshToken();
  Future<void> saveTokens(TokenPair tokens);

  /// Profil public obtenu à la connexion (id/email/nom/rôle) — nécessaire
  /// pour restaurer une session : `/auth/refresh` ne renvoie que les tokens.
  Future<String?> readCachedUser();
  Future<void> saveCachedUser(String json);

  /// Jetons d'accès aux commandes passées en invité (`orderId → token`).
  /// Ces secrets sont distincts de la session : un logout ne les supprime pas,
  /// seule la récupération du compte (`POST /auth/claim`) les consomme.
  Future<Map<String, String>> readGuestOrderTokens();
  Future<void> saveGuestOrderToken(String orderId, String token);
  Future<void> clearGuestOrderTokens();

  Future<void> clear();
}

/// Encode le registre des jetons invités sans jamais exposer le brut JSON.
extension GuestTokenCodec on Map<String, String> {
  String encodeGuestTokens() => jsonEncode(this);

  static Map<String, String> decodeGuestTokens(String? raw) {
    if (raw == null || raw.isEmpty) return <String, String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return <String, String>{};
      return decoded.map(
        (key, value) => MapEntry<String, String>('$key', '$value'),
      );
    } on Object {
      return <String, String>{};
    }
  }
}

/// Stockage en mémoire, utilisé par les tests et par le fallback sûr.
/// Rien n'est écrit sur le disque : la session est perdue au redémarrage, ce
/// qui est préférable à un secret persisté en clair.
class InMemoryTokenStorage implements TokenStorage {
  final Map<String, String> _values = <String, String>{};

  @override
  Future<TokenPair?> readTokens() async {
    final access = _values['access'];
    final refresh = _values['refresh'];
    if (access == null && refresh == null) return null;
    return TokenPair(
      accessToken: access ?? '',
      refreshToken: refresh ?? '',
      accessExpiresIn: _values['expiresIn'] ?? '15m',
    );
  }

  @override
  Future<String?> readAccessToken() async => _values['access'];

  @override
  Future<String?> readRefreshToken() async => _values['refresh'];

  @override
  Future<void> saveTokens(TokenPair tokens) async {
    _values['access'] = tokens.accessToken;
    _values['refresh'] = tokens.refreshToken;
    _values['expiresIn'] = tokens.accessExpiresIn;
  }

  @override
  Future<String?> readCachedUser() async => _values['user'];

  @override
  Future<void> saveCachedUser(String json) async => _values['user'] = json;

  @override
  Future<Map<String, String>> readGuestOrderTokens() async =>
      GuestTokenCodec.decodeGuestTokens(_values['guestOrders']);

  @override
  Future<void> saveGuestOrderToken(String orderId, String token) async {
    final all = await readGuestOrderTokens();
    all[orderId] = token;
    _values['guestOrders'] = all.encodeGuestTokens();
  }

  @override
  Future<void> clearGuestOrderTokens() async =>
      _values.remove('guestOrders');

  @override
  Future<void> clear() async => _values.clear();
}

/// Stockage natif Keychain/Keystore via `flutter_secure_storage`.
///
/// Sur web ou dans les tests (plugin non enregistré), on bascule une fois
/// pour toutes les opérations vers [InMemoryTokenStorage] : aucun secret
/// n'est jamais écrit dans `SharedPreferences` ou `localStorage` en clair.
class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage({FlutterSecureStorage? storage, TokenStorage? fallback})
    : _storage = storage ?? const FlutterSecureStorage(),
      _fallback = fallback ?? InMemoryTokenStorage();

  final FlutterSecureStorage _storage;
  final TokenStorage _fallback;
  bool _useFallback = false;

  static const _kAccess = 'kimchi_access_token';
  static const _kRefresh = 'kimchi_refresh_token';
  static const _kExpiresIn = 'kimchi_access_expires_in';
  static const _kUser = 'kimchi_auth_user';
  static const _kGuestOrders = 'kimchi_guest_order_tokens';

  Future<T> _run<T>(
    Future<T> Function() secure,
    Future<T> Function() memory,
  ) async {
    if (_useFallback) return memory();
    try {
      return await secure();
    } on Object {
      // Plateforme non supportée / canal de plugin indisponible : mémoire seule.
      _useFallback = true;
      return memory();
    }
  }

  @override
  Future<TokenPair?> readTokens() => _run(() async {
    final access = await _storage.read(key: _kAccess);
    final refresh = await _storage.read(key: _kRefresh);
    if (access == null && refresh == null) return null;
    return TokenPair(
      accessToken: access ?? '',
      refreshToken: refresh ?? '',
      accessExpiresIn: await _storage.read(key: _kExpiresIn) ?? '15m',
    );
  }, () => _fallback.readTokens());

  @override
  Future<String?> readAccessToken() => _run(
    () => _storage.read(key: _kAccess),
    () => _fallback.readAccessToken(),
  );

  @override
  Future<String?> readRefreshToken() => _run(
    () => _storage.read(key: _kRefresh),
    () => _fallback.readRefreshToken(),
  );

  @override
  Future<void> saveTokens(TokenPair tokens) => _run(() async {
    await _storage.write(key: _kAccess, value: tokens.accessToken);
    await _storage.write(key: _kRefresh, value: tokens.refreshToken);
    await _storage.write(key: _kExpiresIn, value: tokens.accessExpiresIn);
  }, () => _fallback.saveTokens(tokens));

  @override
  Future<String?> readCachedUser() =>
      _run(() => _storage.read(key: _kUser), () => _fallback.readCachedUser());

  @override
  Future<void> saveCachedUser(String json) => _run(
    () => _storage.write(key: _kUser, value: json),
    () => _fallback.saveCachedUser(json),
  );

  @override
  Future<Map<String, String>> readGuestOrderTokens() => _run(
    () async => GuestTokenCodec.decodeGuestTokens(
      await _storage.read(key: _kGuestOrders),
    ),
    () => _fallback.readGuestOrderTokens(),
  );

  @override
  Future<void> saveGuestOrderToken(String orderId, String token) => _run(
    () async {
      final all = await readGuestOrderTokens();
      all[orderId] = token;
      await _storage.write(
        key: _kGuestOrders,
        value: all.encodeGuestTokens(),
      );
    },
    () => _fallback.saveGuestOrderToken(orderId, token),
  );

  @override
  Future<void> clearGuestOrderTokens() => _run(
    () => _storage.delete(key: _kGuestOrders),
    () => _fallback.clearGuestOrderTokens(),
  );

  @override
  Future<void> clear() => _run(() async {
    // Pas de deleteAll() : on ne touche pas aux autres secrets de l'app.
    for (final key in [_kAccess, _kRefresh, _kExpiresIn, _kUser]) {
      await _storage.delete(key: key);
    }
  }, () => _fallback.clear());
}
