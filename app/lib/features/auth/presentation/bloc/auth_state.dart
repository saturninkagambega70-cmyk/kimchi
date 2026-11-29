import 'package:equatable/equatable.dart';

import '../../../../core/error/errors.dart';
import '../../domain/entities/auth_session.dart';

enum AuthStatus { unknown, authenticating, guest, authenticated, failure }

final class AuthState extends Equatable {
  const AuthState._({required this.status, this.session, this.failure});

  const AuthState.unknown() : this._(status: AuthStatus.unknown);
  const AuthState.authenticating() : this._(status: AuthStatus.authenticating);
  const AuthState.guest() : this._(status: AuthStatus.guest);
  const AuthState.authenticated(AuthSession session)
    : this._(status: AuthStatus.authenticated, session: session);
  const AuthState.failure(Failure failure)
    : this._(status: AuthStatus.failure, failure: failure);

  final AuthStatus status;
  final AuthSession? session;
  final Failure? failure;

  AuthUser? get user => session?.user;
  bool get isAuthenticated => status == AuthStatus.authenticated;
  bool get isGuest => status == AuthStatus.guest;
  bool get isSubmitting => status == AuthStatus.authenticating;

  @override
  List<Object?> get props => [status, session, failure];
}
