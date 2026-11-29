import 'package:dio/dio.dart';

import '../error/errors.dart';

/// Traduction UNIQUE `DioException` → `Failure`.
///
/// Tout ce qui est spécifique à Dio reste ici (et dans `ApiClient`) : ni le
/// domain ni la presentation n'importent Dio.
Failure mapDioException(DioException exception) {
  final response = exception.response;
  if (response != null && response.statusCode != null) {
    return mapErrorResponse(
      statusCode: response.statusCode!,
      body: response.data,
    );
  }

  return switch (exception.type) {
    DioExceptionType.connectionTimeout ||
    DioExceptionType.sendTimeout ||
    DioExceptionType.receiveTimeout => const NetworkFailure(
      message: 'timeout',
      code: 'timeout',
    ),
    DioExceptionType.cancel => const NetworkFailure(
      message: 'request_cancelled',
      code: 'cancelled',
    ),
    DioExceptionType.badCertificate => const NetworkFailure(
      message: 'bad_certificate',
      code: 'bad_certificate',
    ),
    DioExceptionType.connectionError ||
    DioExceptionType.badResponse ||
    DioExceptionType.transformTimeout ||
    DioExceptionType.unknown => const NetworkFailure(),
  };
}

/// Mappe le format d'erreur uniforme de l'API :
/// `{ "error": { "code", "message", "details?" } }`.
///
/// Les `details` Zod sont une liste `{path, message}` (préfixe `body.`).
/// L'API renvoie actuellement 400 pour la validation Zod ; 422 est déjà
/// pris en charge pour les erreurs métier par champ à venir.
Failure mapErrorResponse({required int statusCode, required Object? body}) {
  final envelope = asStringKeyedMap(body);
  final error = asStringKeyedMap(envelope?['error']) ?? envelope;
  final message = error?['message']?.toString() ?? _defaultMessage(statusCode);
  final code = error?['code']?.toString();
  final fields = _fieldErrors(error?['details']);

  if (statusCode == 401 || statusCode == 403) {
    return AuthFailure(message, code: code, statusCode: statusCode);
  }
  if (statusCode == 429) {
    return AuthFailure(
      message,
      code: code ?? 'rate_limited',
      statusCode: statusCode,
    );
  }
  return ServerFailure(
    message,
    statusCode: statusCode,
    code: code,
    fieldErrors: fields,
  );
}

/// Convertit une map JSON (ou une map dynamique) en `Map<String, dynamic>`.
/// Utilisé aussi par `ApiClient` pour lire la enveloppe `tokens`.
Map<String, dynamic>? asStringKeyedMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((key, value) => MapEntry<String, dynamic>('$key', value));
  }
  return null;
}

String _defaultMessage(int statusCode) => switch (statusCode) {
  400 || 422 => 'validation_error',
  401 => 'unauthorized',
  403 => 'forbidden',
  404 => 'not_found',
  409 => 'conflict',
  429 => 'rate_limited',
  >= 500 => 'server_error',
  _ => 'request_error',
};

List<FieldError> _fieldErrors(Object? details) {
  final errors = <FieldError>[];
  if (details is List) {
    for (final entry in details) {
      final map = asStringKeyedMap(entry);
      if (map == null) continue;
      final path = (map['path'] ?? map['field'] ?? '').toString();
      final message = (map['message'] ?? map['error'] ?? '').toString();
      if (path.isEmpty && message.isEmpty) continue;
      errors.add(FieldError(_normalizeField(path), message));
    }
  } else if (details is Map) {
    for (final entry in details.entries) {
      final value = entry.value;
      final message = value is List
          ? value.map((e) => e.toString()).join(', ')
          : value.toString();
      errors.add(FieldError(_normalizeField(entry.key.toString()), message));
    }
  }
  return List.unmodifiable(errors);
}

String _normalizeField(String path) {
  var field = path.trim();
  if (field.startsWith('body.')) field = field.substring(5);
  while (field.startsWith('.')) {
    field = field.substring(1);
  }
  return field.isEmpty ? 'unknown' : field;
}
