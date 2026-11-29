import 'package:equatable/equatable.dart';

import '../../domain/entities/auth_session.dart';

sealed class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => [];
}

/// Restaure la session (tokens + profil mis en cache) au démarrage.
final class AuthStarted extends AuthEvent {
  const AuthStarted();
}

final class AuthLoginSubmitted extends AuthEvent {
  const AuthLoginSubmitted({required this.email, required this.password});

  final String email;
  final String password;

  @override
  List<Object?> get props => [email, password];
}

final class AuthRegisterSubmitted extends AuthEvent {
  const AuthRegisterSubmitted({
    required this.name,
    required this.email,
    required this.password,
    this.phone,
    this.role = AuthRole.customer,
  });

  final String name;
  final String email;
  final String password;
  final String? phone;
  final AuthRole role;

  @override
  List<Object?> get props => [name, email, password, phone, role];
}

final class AuthSessionRefreshed extends AuthEvent {
  const AuthSessionRefreshed();
}

final class AuthLoggedOut extends AuthEvent {
  const AuthLoggedOut();
}

/// 401 métier : le token est périmé ou révoqué. On efface la session locale
/// (sans refaire de refresh réseau, déjà tenté par l'intercepteur) et on passe
/// en invité pour que le guard du routeur laisse la porte de connexion ouverte.
final class AuthSessionExpired extends AuthEvent {
  const AuthSessionExpired();
}
