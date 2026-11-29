import '../../../../core/error/errors.dart';
import '../../../../core/i18n/i18n.dart';

///Traduction des `Failure` en textes i18n. Le message brut de l'API n'est
/// jamais une clé de catalogue : on l'utilise seulement pour les erreurs de
/// champ, où il vient du serveur et reste lisible tel quel.
String authFailureMessage(Failure failure) => switch (failure) {
  NetworkFailure() => t('auth.errors.network'),
  CacheFailure() => t('auth.errors.cache'),
  AuthFailure(:final code, :final statusCode) => switch (code) {
    'rate_limited' => t('auth.errors.rateLimited'),
    'forbidden' || 'access_denied' => t('common.accessDenied'),
    'unauthorized' when statusCode == 401 => t(
      'auth.errors.invalidCredentials',
    ),
    'unauthorized' => t('auth.errors.sessionExpired'),
    _ => t('auth.errors.server'),
  },
  ServerFailure(:final code, :final fieldErrors) => switch (code) {
    'conflict' => t('auth.errors.emailTaken'),
    'validation' || 'validation_error' when fieldErrors.isNotEmpty => t(
      'auth.errors.validation',
    ),
    _ => t('auth.errors.server'),
  },
};

/// Message d'un champ 422/400, ou `null` si l'erreur n'est pas liée au champ.
String? authFieldError(String field, Failure? failure) {
  if (failure is! ServerFailure) return null;
  final fieldError = failure.fieldError(field);
  if (fieldError == null) return null;
  if (field == 'email' && failure.code == 'conflict') {
    return t('auth.errors.emailTaken');
  }
  return fieldError.message;
}
