import 'dart:async';

import 'package:dio/dio.dart';

import 'token_storage.dart';

/// Récupère un nouveau couple de tokens à partir du refresh token présenté.
/// Les erreurs levées ici sont déjà des `Failure` (voir `ApiClient`).
typedef RefreshTokens = Future<TokenPair> Function(String refreshToken);

/// Intercepteur auth : pose le Bearer, et sur 401 déclenche UN SEUL refresh
/// pour N requêtes concurrentes (file d'attente par `Completer`).
///
/// Sans cette file, trois 401 simultanés présenteraient trois fois le même
/// refresh token : avec la rotation côté API, le premier réussit et les
/// suivants révoquent toute la chaîne de sessions.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required this.dio,
    required this.tokenStorage,
    required this.refreshTokens,
    required this.onRefreshFailure,
  });

  final Dio dio;
  final TokenStorage tokenStorage;
  final RefreshTokens refreshTokens;
  final Future<void> Function() onRefreshFailure;

  /// Mis dans `RequestOptions.extra` par `ApiClient` pour `/auth/login`,
  /// `/auth/register` et toute route publique.
  static const skipAuthKey = 'kimchiSkipAuth';
  static const _retriedKey = 'kimchiRetried';

  Completer<TokenPair>? _inFlight;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (options.extra[skipAuthKey] == true ||
        options.headers.containsKey('Authorization')) {
      handler.next(options);
      return;
    }
    tokenStorage.readAccessToken().then(
      (token) {
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
      onError: (Object _) {
        // Stockage indisponible : on tente la requête en invité plutôt que
        // de bloquer l'app ; le mapping d'erreurs reste inchangé.
        handler.next(options);
      },
    );
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final request = err.requestOptions;
    final isUnauthorized = err.response?.statusCode == 401;
    final alreadyRetried = request.extra[_retriedKey] == true;
    final isPublic = request.extra[skipAuthKey] == true;

    if (!isUnauthorized || alreadyRetried || isPublic) {
      handler.next(err);
      return;
    }

    String? refreshToken;
    try {
      refreshToken = await tokenStorage.readRefreshToken();
    } on Object {
      refreshToken = null;
    }
    if (refreshToken == null || refreshToken.isEmpty) {
      await onRefreshFailure();
      handler.next(err);
      return;
    }

    try {
      final tokens = await _refreshOnce(refreshToken);
      request.extra[_retriedKey] = true;
      request.headers['Authorization'] = 'Bearer ${tokens.accessToken}';
      handler.resolve(await dio.fetch<dynamic>(request));
    } on Object {
      await onRefreshFailure();
      // On relaie le 401 d'origine : `ApiClient` le mappe en `AuthFailure`.
      handler.next(err);
    }
  }

  /// Un seul refresh réel ; les 401 concurrents attendent le même completer.
  Future<TokenPair> _refreshOnce(String refreshToken) {
    final pending = _inFlight;
    if (pending != null) return pending.future;

    final completer = Completer<TokenPair>();
    _inFlight = completer;
    // Le premier caller utilise la valeur directe : on attache un handler
    // au future pour éviter un "Unhandled error" si personne d'autre n'écoute.
    completer.future.then<void>((_) {}, onError: (Object _, StackTrace _) {});

    refreshTokens(refreshToken)
        .then(
          completer.complete,
          onError: (Object e, StackTrace s) {
            completer.completeError(e, s);
          },
        )
        .whenComplete(() => _inFlight = null);

    return completer.future;
  }
}
