import 'package:equatable/equatable.dart';

/// Entités auth — Dart pur : ni Flutter, ni Dio, ni JSON.
/// Le parallèle côté API est `publicUser()` + `AuthTokens` (`auth.service.ts`).

enum AuthRole { customer, restaurant, admin }

extension AuthRoleX on AuthRole {
  String get apiValue => switch (this) {
    AuthRole.customer => 'customer',
    AuthRole.restaurant => 'restaurant',
    AuthRole.admin => 'admin',
  };
}

AuthRole authRoleFromApi(String value) => switch (value) {
  'customer' => AuthRole.customer,
  'restaurant' => AuthRole.restaurant,
  'admin' => AuthRole.admin,
  _ => throw FormatException('Rôle inconnu : $value'),
};

class AuthUser extends Equatable {
  const AuthUser({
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

  @override
  List<Object?> get props => [id, email, name, phone, role, restaurantId];
}

class AuthTokens extends Equatable {
  const AuthTokens({
    required this.accessToken,
    required this.refreshToken,
    this.accessExpiresIn = '15m',
  });

  final String accessToken;
  final String refreshToken;
  final String accessExpiresIn;

  @override
  List<Object?> get props => [accessToken, refreshToken, accessExpiresIn];
}

class AuthSession extends Equatable {
  const AuthSession({required this.user, required this.tokens});

  final AuthUser user;
  final AuthTokens tokens;

  AuthSession copyWith({AuthUser? user, AuthTokens? tokens}) {
    return AuthSession(user: user ?? this.user, tokens: tokens ?? this.tokens);
  }

  @override
  List<Object?> get props => [user, tokens];
}
