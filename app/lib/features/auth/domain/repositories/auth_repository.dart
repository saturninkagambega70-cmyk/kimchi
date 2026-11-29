import '../../../../core/error/errors.dart';
import '../entities/auth_session.dart';

/// Contrat domain — aucune implémentation, aucun package Flutter/Dio ici.
/// Toutes les erreurs sont des `Failure` dans un `Result`, jamais des throws.
abstract class AuthRepository {
  Future<Result<AuthSession, Failure>> login({
    required String email,
    required String password,
  });

  Future<Result<AuthSession, Failure>> register({
    required String name,
    required String email,
    required String password,
    String? phone,
    AuthRole role = AuthRole.customer,
  });

  /// `null` = invité (aucun token valide). Le refresh est tenté pour restaurer
  /// une session persistée et faire tourner le refresh token.
  Future<Result<AuthSession?, Failure>> restoreSession();

  Future<Result<AuthSession, Failure>> refreshSession();

  /// `true` = session côté serveur révoquée ; `false` = hors-ligne mais
  /// tokens locaux effacés quand même (déconnexion toujours locale).
  Future<Result<bool, Failure>> logout();
}
