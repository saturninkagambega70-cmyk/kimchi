import 'dart:convert';

import 'package:dio/dio.dart';

import '../error/errors.dart';
import 'api_error_mapper.dart';
import 'auth_interceptor.dart';
import 'token_storage.dart';

/// Client HTTP unique de l'app. Tout le spécifique Dio est confiné ici et
/// dans `api_error_mapper.dart`.
///
/// `API_URL` est fourni au build par `--dart-define=API_URL=http://…`.
/// Le suffixe `/api/v1` est ajouté une seule fois, que le define contienne
/// ou non la version — l'API monte bien ses routes sous `/api/v1`.
class ApiClient {
  ApiClient({
    TokenStorage? tokenStorage,
    String? baseUrl,
    Dio? dio,
    Dio? refreshDio,
    HttpClientAdapter? httpClientAdapter,
  }) : tokenStorage = tokenStorage ?? InMemoryTokenStorage(),
       baseUrl = normalizeBaseUrl(baseUrl ?? baseUrlFromEnvironment()) {
    final options = _options(this.baseUrl);
    _dio = dio ?? Dio(options);
    // Dio sans intercepteur : un refresh ne doit jamais se rafraîchir lui-même.
    _refreshDio = refreshDio ?? Dio(_options(this.baseUrl));
    if (httpClientAdapter != null) {
      _dio.httpClientAdapter = httpClientAdapter;
      _refreshDio.httpClientAdapter = httpClientAdapter;
    }
    _dio.interceptors.add(
      AuthInterceptor(
        dio: _dio,
        tokenStorage: this.tokenStorage,
        refreshTokens: refreshTokens,
        onRefreshFailure: this.tokenStorage.clear,
      ),
    );
  }

  static const _defaultBaseUrl = 'http://10.0.2.2:4000';
  static const _dartDefineUrl = String.fromEnvironment('API_URL');

  final TokenStorage tokenStorage;
  final String baseUrl;
  late final Dio _dio;
  late final Dio _refreshDio;

  static String baseUrlFromEnvironment() => normalizeBaseUrl(
    _dartDefineUrl.isEmpty ? _defaultBaseUrl : _dartDefineUrl,
  );

  static String normalizeBaseUrl(String raw) {
    var url = raw.trim();
    if (url.isEmpty) url = _defaultBaseUrl;
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    if (!url.endsWith('/api/v1')) url = '$url/api/v1';
    return url;
  }

  static BaseOptions _options(String url) => BaseOptions(
    baseUrl: url,
    // L'API est hebergée sur Render (plan free) : apres inactivite le service
    // se reveille en 30-50 s. Un timeout de 10 s affichait a tort
    // « Pas de connexion » des que le demo commençait.
    connectTimeout: const Duration(seconds: 60),
    sendTimeout: const Duration(seconds: 60),
    receiveTimeout: const Duration(seconds: 60),
    headers: const {'Content-Type': 'application/json'},
  );

  Future<Map<String, dynamic>> getJson(
    String path, {
    bool authenticated = false,
    Map<String, String>? headers,
  }) async {
    final data = await _send(
      'GET',
      path,
      authenticated: authenticated,
      headers: headers,
    );
    return asJson(data);
  }

  Future<Map<String, dynamic>> postJson(
    String path, {
    Map<String, dynamic>? data,
    bool authenticated = false,
    Map<String, String>? headers,
  }) async {
    final body = await _send(
      'POST',
      path,
      data: data,
      authenticated: authenticated,
      headers: headers,
    );
    return asJson(body);
  }

  /// Pour `/auth/logout` (204, aucun corps JSON).
  Future<void> postVoid(
    String path, {
    Map<String, dynamic>? data,
    bool authenticated = false,
  }) async {
    await _send('POST', path, data: data, authenticated: authenticated);
  }

  /// PATCH JSON (statut commande, restaurant) — même mapping d'erreur que
  /// `getJson`/`postJson` : aucun `DioException` ne sort de cette couche.
  Future<Map<String, dynamic>> patchJson(
    String path, {
    Map<String, dynamic>? data,
    bool authenticated = false,
  }) async {
    final body = await _send(
      'PATCH',
      path,
      data: data,
      authenticated: authenticated,
    );
    return asJson(body);
  }

  /// DELETE (204 sans corps) pour favoris/adresses.
  Future<void> deleteVoid(String path, {bool authenticated = false}) async {
    await _send('DELETE', path, authenticated: authenticated);
  }

  /// Refresh hors intercepteur, utilisé par [AuthInterceptor] en cas de 401.
  /// Stocke immédiatement le nouveau couple (rotation côté API).
  Future<TokenPair> refreshTokens(String refreshToken) async {
    try {
      final response = await _refreshDio.post<dynamic>(
        '/auth/refresh',
        data: {'refreshToken': refreshToken},
      );
      final json = asJson(response.data);
      final tokens = asStringKeyedMap(json['tokens']);
      final access = tokens?['accessToken']?.toString();
      final refresh = tokens?['refreshToken']?.toString();
      if (access == null ||
          access.isEmpty ||
          refresh == null ||
          refresh.isEmpty) {
        throw const ServerFailure(
          'Réponse API invalide',
          statusCode: 200,
          code: 'malformed_response',
        );
      }
      final pair = TokenPair(
        accessToken: access,
        refreshToken: refresh,
        accessExpiresIn: tokens?['accessExpiresIn']?.toString() ?? '15m',
      );
      await tokenStorage.saveTokens(pair);
      return pair;
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }

  Future<Object?> _send(
    String method,
    String path, {
    Map<String, dynamic>? data,
    required bool authenticated,
    Map<String, String>? headers,
  }) async {
    try {
      final response = await _dio.request<dynamic>(
        path,
        data: data,
        options: Options(
          method: method,
          headers: headers,
          extra: authenticated
              ? const <String, dynamic>{}
              : const <String, dynamic>{AuthInterceptor.skipAuthKey: true},
        ),
      );
      return response.data;
    } on DioException catch (error) {
      throw mapDioException(error);
    }
  }

  /// Corps JSON attendu : map native ou chaîne JSON (selon le content-type).
  static Map<String, dynamic> asJson(Object? data) {
    final map = asStringKeyedMap(data);
    if (map != null) return map;
    if (data is String && data.isNotEmpty) {
      final decoded = jsonDecode(data);
      final decodedMap = asStringKeyedMap(decoded);
      if (decodedMap != null) return decodedMap;
    }
    throw const ServerFailure(
      'Réponse API invalide',
      statusCode: 200,
      code: 'malformed_response',
    );
  }
}
