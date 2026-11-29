import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/core/network/api_error_mapper.dart';

DioException _httpError(int status, Object body) {
  final requestOptions = RequestOptions(path: '/auth/login');
  return DioException(
    requestOptions: requestOptions,
    type: DioExceptionType.badResponse,
    response: Response<dynamic>(
      requestOptions: requestOptions,
      statusCode: status,
      data: body,
    ),
  );
}

void main() {
  group(
    'mapDioException — enveloppe { error: { code, message, details? } }',
    () {
      test('401 → AuthFailure avec le message de l’API', () {
        final failure = mapDioException(
          _httpError(401, {
            'error': {
              'code': 'unauthorized',
              'message': 'Email ou mot de passe incorrect',
            },
          }),
        );

        expect(failure, isA<AuthFailure>());
        expect(failure.message, 'Email ou mot de passe incorrect');
        expect((failure as AuthFailure).statusCode, 401);
      });

      test('429 → AuthFailure rate_limited', () {
        final failure = mapDioException(
          _httpError(429, {
            'error': {'code': 'rate_limited', 'message': 'Trop de tentatives'},
          }),
        );

        expect(failure, isA<AuthFailure>());
        expect(failure.code, 'rate_limited');
      });

      test(
        '422 → ServerFailure avec erreurs par champ (body.email → email)',
        () {
          final failure = mapDioException(
            _httpError(422, {
              'error': {
                'code': 'validation',
                'message': 'Validation échouée',
                'details': [
                  {'path': 'body.email', 'message': 'Email invalide'},
                  {'path': 'body.password', 'message': '8 caractères minimum'},
                ],
              },
            }),
          );

          expect(failure, isA<ServerFailure>());
          final server = failure as ServerFailure;
          expect(server.statusCode, 422);
          expect(server.fieldErrors, hasLength(2));
          expect(server.fieldError('email')?.message, 'Email invalide');
          expect(
            server.fieldError('password')?.message,
            '8 caractères minimum',
          );
          expect(server.fieldError('name'), isNull);
        },
      );

      test('400 Zod (validation actuelle de l’API) → champs aussi', () {
        final failure = mapErrorResponse(
          statusCode: 400,
          body: {
            'error': {
              'code': 'bad_request',
              'message': 'Validation échouée',
              'details': [
                {'path': 'body.name', 'message': 'Nom requis'},
              ],
            },
          },
        );

        expect(failure, isA<ServerFailure>());
        expect(
          (failure as ServerFailure).fieldError('name')?.message,
          'Nom requis',
        );
      });

      test('détails sous forme de map → chaque clé devient un champ', () {
        final failure = mapErrorResponse(
          statusCode: 422,
          body: {
            'error': {
              'code': 'validation',
              'message': 'Validation échouée',
              'details': {
                'email': ['Déjà utilisé', 'Email invalide'],
              },
            },
          },
        );

        expect(
          (failure as ServerFailure).fieldError('email')?.message,
          'Déjà utilisé, Email invalide',
        );
      });

      test('500 sans corps exploitable → ServerFailure status 500', () {
        final failure = mapDioException(_httpError(500, 'oops'));

        expect(failure, isA<ServerFailure>());
        expect((failure as ServerFailure).statusCode, 500);
      });
    },
  );

  group('mapDioException — erreurs réseau', () {
    test('timeout → NetworkFailure (pas ServerFailure)', () {
      final failure = mapDioException(
        DioException(
          requestOptions: RequestOptions(path: '/auth/login'),
          type: DioExceptionType.receiveTimeout,
        ),
      );

      expect(failure, isA<NetworkFailure>());
      expect(failure.code, 'timeout');
    });

    test('connexion refusée → NetworkFailure', () {
      final failure = mapDioException(
        DioException(
          requestOptions: RequestOptions(path: '/auth/login'),
          type: DioExceptionType.connectionError,
        ),
      );

      expect(failure, isA<NetworkFailure>());
    });
  });
}
