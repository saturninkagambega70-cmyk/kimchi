import '../../../../core/network/api_client.dart';
import '../../../../core/network/token_storage.dart';
import '../domain/entities/auth_session.dart';
import 'models/auth_models.dart';

/// Accès HTTP brut à `/auth/*`. Les erreurs Dio sont déjà converties en
/// `Failure` par `ApiClient` ; aucun `try/catch` dispersé ici.
class AuthRemoteDataSource {
  const AuthRemoteDataSource(this._api);

  final ApiClient _api;

  Future<AuthSessionModel> login({
    required String email,
    required String password,
  }) async {
    final json = await _api.postJson(
      '/auth/login',
      data: {'email': email.trim().toLowerCase(), 'password': password},
    );
    return AuthSessionModel.fromJson(json);
  }

  Future<AuthSessionModel> register({
    required String name,
    required String email,
    required String password,
    String? phone,
    AuthRole role = AuthRole.customer,
  }) async {
    final data = <String, dynamic>{
      'name': name.trim(),
      'email': email.trim().toLowerCase(),
      'password': password,
      'role': role.apiValue,
    };
    final cleanedPhone = phone?.trim();
    if (cleanedPhone != null && cleanedPhone.isNotEmpty) {
      data['phone'] = cleanedPhone;
    }
    final json = await _api.postJson('/auth/register', data: data);
    return AuthSessionModel.fromJson(json);
  }

  /// Rotation du refresh token (réponse `{tokens}` sans profil).
  Future<TokenPair> refresh(String refreshToken) =>
      _api.refreshTokens(refreshToken);

  /// La route API `/auth/logout` attend le refresh token dans le body.
  Future<void> logout(String refreshToken) =>
      _api.postVoid('/auth/logout', data: {'refreshToken': refreshToken});
}
