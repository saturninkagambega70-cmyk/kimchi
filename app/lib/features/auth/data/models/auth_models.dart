import 'package:equatable/equatable.dart';

import '../../../../core/network/api_error_mapper.dart';
import '../../../../core/network/token_storage.dart';
import '../../domain/entities/auth_session.dart';

/// DTO JSON ↔ entités. Toute anomalie de forme lève `FormatException` :
/// le repository la convertit en `ServerFailure`, jamais en crash.

class AuthUserModel extends Equatable {
  const AuthUserModel({
    required this.id,
    required this.email,
    required this.name,
    this.phone,
    this.role = AuthRole.customer,
    this.restaurantId,
  });

  final String id;
  final String email;
  final String name;
  final String? phone;
  final AuthRole role;
  final String? restaurantId;

  factory AuthUserModel.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString();
    final email = json['email']?.toString();
    final name = json['name']?.toString();
    if (id == null || id.isEmpty || email == null || email.isEmpty) {
      throw const FormatException('Réponse API invalide : user incomplet');
    }
    return AuthUserModel(
      id: id,
      email: email,
      name: name?.isEmpty ?? true ? email : name!,
      phone: json['phone']?.toString(),
      role: authRoleFromApi(json['role']?.toString() ?? 'customer'),
      restaurantId: json['restaurantId']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'name': name,
    'phone': phone,
    'role': role.apiValue,
    'restaurantId': restaurantId,
  };

  AuthUser toEntity() => AuthUser(
    id: id,
    email: email,
    name: name,
    phone: phone,
    role: role,
    restaurantId: restaurantId,
  );

  @override
  List<Object?> get props => [id, email, name, phone, role, restaurantId];
}

class AuthTokensModel extends Equatable {
  const AuthTokensModel({
    required this.accessToken,
    required this.refreshToken,
    this.accessExpiresIn = '15m',
  });

  final String accessToken;
  final String refreshToken;
  final String accessExpiresIn;

  /// login/register → `{user, tokens}` ; refresh → `{tokens}`.
  factory AuthTokensModel.fromJson(Map<String, dynamic> json) {
    final tokens =
        asStringKeyedMap(json['tokens']) ??
        (json.containsKey('accessToken') ? json : null);
    if (tokens == null) {
      throw const FormatException('Réponse API invalide : tokens manquants');
    }
    final access = tokens['accessToken']?.toString();
    final refresh = tokens['refreshToken']?.toString();
    if (access == null ||
        access.isEmpty ||
        refresh == null ||
        refresh.isEmpty) {
      throw const FormatException('Réponse API invalide : tokens incomplets');
    }
    return AuthTokensModel(
      accessToken: access,
      refreshToken: refresh,
      accessExpiresIn: tokens['accessExpiresIn']?.toString() ?? '15m',
    );
  }

  factory AuthTokensModel.fromTokenPair(TokenPair pair) => AuthTokensModel(
    accessToken: pair.accessToken,
    refreshToken: pair.refreshToken,
    accessExpiresIn: pair.accessExpiresIn,
  );

  TokenPair toTokenPair() => TokenPair(
    accessToken: accessToken,
    refreshToken: refreshToken,
    accessExpiresIn: accessExpiresIn,
  );

  AuthTokens toEntity() => AuthTokens(
    accessToken: accessToken,
    refreshToken: refreshToken,
    accessExpiresIn: accessExpiresIn,
  );

  @override
  List<Object?> get props => [accessToken, refreshToken, accessExpiresIn];
}

class AuthSessionModel extends Equatable {
  const AuthSessionModel({required this.user, required this.tokens});

  final AuthUserModel user;
  final AuthTokensModel tokens;

  factory AuthSessionModel.fromJson(Map<String, dynamic> json) {
    final user =
        asStringKeyedMap(json['user']) ??
        (throw const FormatException('Réponse API invalide : user manquant'));
    return AuthSessionModel(
      user: AuthUserModel.fromJson(user),
      tokens: AuthTokensModel.fromJson(json),
    );
  }

  AuthSession toEntity() =>
      AuthSession(user: user.toEntity(), tokens: tokens.toEntity());

  @override
  List<Object?> get props => [user, tokens];
}
