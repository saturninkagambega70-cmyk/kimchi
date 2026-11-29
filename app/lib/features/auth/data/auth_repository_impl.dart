import 'dart:convert';

import '../../../../core/error/errors.dart';
import '../../../../core/network/api_error_mapper.dart';
import '../../../../core/network/token_storage.dart';
import '../domain/entities/auth_session.dart';
import '../domain/repositories/auth_repository.dart';
import 'auth_remote_data_source.dart';
import 'models/auth_models.dart';

/// Frontière `data/` : convertit DTO/JSON en entités et enveloppe TOUT dans
/// un `Result`. Le domain et le bloc ne voient jamais Dio ni FormatException.
class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl(this._remote, this._storage);

  final AuthRemoteDataSource _remote;
  final TokenStorage _storage;

  static const _malformed = ServerFailure(
    'Réponse API invalide',
    statusCode: 200,
    code: 'malformed_response',
  );

  @override
  Future<Result<AuthSession, Failure>> login({
    required String email,
    required String password,
  }) async {
    try {
      final session = await _remote.login(email: email, password: password);
      await _cache(session);
      return Success<AuthSession, Failure>(session.toEntity());
    } on Failure catch (failure) {
      return FailureResult<AuthSession, Failure>(failure);
    } on FormatException catch (_) {
      return const FailureResult<AuthSession, Failure>(_malformed);
    }
  }

  @override
  Future<Result<AuthSession, Failure>> register({
    required String name,
    required String email,
    required String password,
    String? phone,
    AuthRole role = AuthRole.customer,
  }) async {
    try {
      final session = await _remote.register(
        name: name,
        email: email,
        password: password,
        phone: phone,
        role: role,
      );
      await _cache(session);
      return Success<AuthSession, Failure>(session.toEntity());
    } on Failure catch (failure) {
      return FailureResult<AuthSession, Failure>(failure);
    } on FormatException catch (_) {
      return const FailureResult<AuthSession, Failure>(_malformed);
    }
  }

  @override
  Future<Result<AuthSession?, Failure>> restoreSession() async {
    try {
      final tokens = await _storage.readTokens();
      if (tokens == null ||
          tokens.accessToken.isEmpty ||
          tokens.refreshToken.isEmpty) {
        return const Success<AuthSession?, Failure>(null);
      }
      final rawUser = await _storage.readCachedUser();
      if (rawUser == null || rawUser.isEmpty) {
        await _safeClear();
        return const Success<AuthSession?, Failure>(null);
      }
      final userMap = asStringKeyedMap(jsonDecode(rawUser));
      if (userMap == null) {
        await _safeClear();
        return const Success<AuthSession?, Failure>(null);
      }
      final user = AuthUserModel.fromJson(userMap);
      // Refresh immédiat : on ne fait pas confiance à un access token
      // potentiellement expiré (15 min côté API).
      final fresh = await _remote.refresh(tokens.refreshToken);
      await _storage.saveTokens(fresh);
      return Success<AuthSession?, Failure>(
        AuthSession(
          user: user.toEntity(),
          tokens: AuthTokensModel.fromTokenPair(fresh).toEntity(),
        ),
      );
    } on Object {
      // Au démarrage, une session invalide/illisible = invité, jamais un crash
      // ni un écran d'erreur bloquant. On efface les secrets restants.
      await _safeClear();
      return const Success<AuthSession?, Failure>(null);
    }
  }

  @override
  Future<Result<AuthSession, Failure>> refreshSession() async {
    try {
      final tokens = await _storage.readTokens();
      final rawUser = await _storage.readCachedUser();
      if (tokens == null ||
          tokens.refreshToken.isEmpty ||
          rawUser == null ||
          rawUser.isEmpty) {
        return const FailureResult<AuthSession, Failure>(
          CacheFailure(code: 'no_session'),
        );
      }
      final userMap = asStringKeyedMap(jsonDecode(rawUser));
      if (userMap == null) {
        return const FailureResult<AuthSession, Failure>(_malformed);
      }
      final user = AuthUserModel.fromJson(userMap);
      final fresh = await _remote.refresh(tokens.refreshToken);
      await _storage.saveTokens(fresh);
      return Success<AuthSession, Failure>(
        AuthSession(
          user: user.toEntity(),
          tokens: AuthTokensModel.fromTokenPair(fresh).toEntity(),
        ),
      );
    } on Failure catch (failure) {
      await _safeClear();
      return FailureResult<AuthSession, Failure>(failure);
    } on FormatException catch (_) {
      await _safeClear();
      return const FailureResult<AuthSession, Failure>(_malformed);
    }
  }

  @override
  Future<Result<bool, Failure>> logout() async {
    try {
      final tokens = await _storage.readTokens();
      // Déconnexion locale d'abord : l'UI ne doit jamais afficher "connecté"
      // si le réseau échoue ensuite.
      await _storage.clear();
      if (tokens == null || tokens.refreshToken.isEmpty) {
        return const Success<bool, Failure>(false);
      }
      try {
        await _remote.logout(tokens.refreshToken);
        return const Success<bool, Failure>(true);
      } on Failure catch (_) {
        return const Success<bool, Failure>(false);
      }
    } on Failure catch (failure) {
      return FailureResult<bool, Failure>(failure);
    }
  }

  Future<void> _cache(AuthSessionModel session) async {
    await _storage.saveTokens(session.tokens.toTokenPair());
    await _storage.saveCachedUser(jsonEncode(session.user.toJson()));
  }

  Future<void> _safeClear() async {
    try {
      await _storage.clear();
    } on Object {
      // Rien à faire : le stockage est déjà indisponible.
    }
  }
}
