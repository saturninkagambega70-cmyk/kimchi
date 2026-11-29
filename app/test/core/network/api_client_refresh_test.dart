import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/network/api_client.dart';
import 'package:kimchi_client/core/network/token_storage.dart';

/// Serveur HTTP factice : le refresh est volontairement lent pour que les
/// trois 401 concurrents aient le temps d'attendre le même `Completer`.
class _FakeAuthAdapter implements HttpClientAdapter {
  int refreshCalls = 0;

  static const _headers = <String, List<String>>{
    'content-type': <String>['application/json'],
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    if (path.endsWith('/auth/refresh')) {
      refreshCalls += 1;
      await Future<void>.delayed(const Duration(milliseconds: 30));
      return ResponseBody.fromString(
        jsonEncode({
          'tokens': {
            'accessToken': 'fresh',
            'refreshToken': 'rotated',
            'accessExpiresIn': '15m',
          },
        }),
        200,
        headers: _headers,
      );
    }
    if (path.endsWith('/protected')) {
      if (options.headers['Authorization'] == 'Bearer fresh') {
        return ResponseBody.fromString('{"ok":true}', 200, headers: _headers);
      }
      return ResponseBody.fromString(
        '{"error":{"code":"unauthorized","message":"Token expiré"}}',
        401,
        headers: _headers,
      );
    }
    return ResponseBody.fromString('{}', 404, headers: _headers);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test(
    '3 requêtes 401 concurrentes → UN seul refresh et rotation stockée',
    () async {
      final storage = InMemoryTokenStorage();
      await storage.saveTokens(
        const TokenPair(accessToken: 'stale', refreshToken: 'old'),
      );
      final adapter = _FakeAuthAdapter();
      final api = ApiClient(
        tokenStorage: storage,
        baseUrl: 'http://test.local',
        httpClientAdapter: adapter,
      );

      final results = await Future.wait([
        api.getJson('/protected', authenticated: true),
        api.getJson('/protected', authenticated: true),
        api.getJson('/protected', authenticated: true),
      ]);

      expect(results.length, 3);
      expect(results.every((json) => json['ok'] == true), isTrue);
      expect(adapter.refreshCalls, 1, reason: 'file d’attente anti-3×401');

      final stored = await storage.readTokens();
      expect(stored?.accessToken, 'fresh');
      expect(stored?.refreshToken, 'rotated');
    },
  );

  test('normalizeBaseUrl ajoute /api/v1 une seule fois', () {
    expect(
      ApiClient.normalizeBaseUrl('http://localhost:4000'),
      'http://localhost:4000/api/v1',
    );
    expect(
      ApiClient.normalizeBaseUrl('http://localhost:4000/api/v1/'),
      'http://localhost:4000/api/v1',
    );
  });
}
