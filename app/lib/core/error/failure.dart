import 'package:equatable/equatable.dart';

/// Erreurs métier de l'app. Pur Dart : aucune dépendance Flutter/Dio.
///
/// Le mapping depuis les erreurs HTTP se fait une seule fois, dans
/// `core/network/api_error_mapper.dart`. Les couches domain/presentation ne
/// voient jamais de `DioException`.
sealed class Failure extends Equatable {
  const Failure(this.message, {this.code});

  /// Message fourni par l'API, ou code stable pour les erreurs locales.
  /// L'UI traduit via `t()` : ce message n'est jamais considéré comme une
  /// chaîne i18n.
  final String message;
  final String? code;

  @override
  List<Object?> get props => [message, code];
}

/// Réseau indisponible, timeout, certificat invalide, requête annulée.
class NetworkFailure extends Failure {
  const NetworkFailure({String message = 'network_error', super.code})
    : super(message);
}

/// Réponse HTTP exploitables (4xx/5xx). Les erreurs de validation 422 (et
/// 400 avec `details` Zod) exposent les champs pour affichage par champ.
class ServerFailure extends Failure {
  const ServerFailure(
    super.message, {
    this.statusCode = 0,
    super.code,
    this.fieldErrors = const <FieldError>[],
  });

  final int statusCode;
  final List<FieldError> fieldErrors;

  bool get hasFieldErrors => fieldErrors.isNotEmpty;

  /// L'API renvoie des chemins Zod du type `body.email` : on cherche aussi
  /// le dernier segment pour tolérer un chemin imbriqué (`body.address.line`).
  FieldError? fieldError(String field) {
    for (final error in fieldErrors) {
      if (error.field == field) return error;
    }
    for (final error in fieldErrors) {
      if (error.field.split('.').last == field) return error;
    }
    return null;
  }

  @override
  List<Object?> get props => [...super.props, statusCode, fieldErrors];
}

/// Une erreur de validation renvoyée par l'API, alignée sur `details[]` Zod.
class FieldError extends Equatable {
  const FieldError(this.field, this.message);

  final String field;
  final String message;

  @override
  List<Object?> get props => [field, message];
}

/// Session invalide / expirée / révoquée, identifiants refusés, accès interdit.
class AuthFailure extends Failure {
  const AuthFailure(super.message, {super.code, this.statusCode = 401});

  final int statusCode;

  @override
  List<Object?> get props => [...super.props, statusCode];
}

/// Échec de lecture/écriture du stockage local (tokens, cache).
class CacheFailure extends Failure {
  const CacheFailure({String message = 'cache_error', super.code})
    : super(message);
}
