import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/errors.dart';
import '../../domain/repositories/auth_repository.dart';
import 'auth_event.dart';
import 'auth_state.dart';

/// Machine à états auth : unknown → guest / authenticated, avec
/// authenticating pendant les appels réseau et failure pour afficher
/// l'erreur + réessayer (F7).
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({required AuthRepository authRepository})
    : _repository = authRepository,
      super(const AuthState.unknown()) {
    on<AuthStarted>(_onStarted);
    on<AuthLoginSubmitted>(_onLogin);
    on<AuthRegisterSubmitted>(_onRegister);
    on<AuthSessionRefreshed>(_onRefreshed);
    on<AuthLoggedOut>(_onLogout);
    on<AuthSessionExpired>(_onSessionExpired);
  }

  final AuthRepository _repository;

  Future<void> _onStarted(AuthStarted event, Emitter<AuthState> emit) async {
    emit(const AuthState.authenticating());
    final result = await _repository.restoreSession();
    // Au démarrage, une session invalide n'est pas une erreur bloquante.
    emit(
      result.when(
        success: (session) => session == null
            ? const AuthState.guest()
            : AuthState.authenticated(session),
        failure: (_) => const AuthState.guest(),
      ),
    );
  }

  Future<void> _onLogin(
    AuthLoginSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthState.authenticating());
    final result = await _repository.login(
      email: event.email,
      password: event.password,
    );
    emit(
      result.when(success: AuthState.authenticated, failure: AuthState.failure),
    );
  }

  Future<void> _onRegister(
    AuthRegisterSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthState.authenticating());
    final result = await _repository.register(
      name: event.name,
      email: event.email,
      password: event.password,
      phone: event.phone,
      role: event.role,
    );
    emit(
      result.when(success: AuthState.authenticated, failure: AuthState.failure),
    );
  }

  Future<void> _onRefreshed(
    AuthSessionRefreshed event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthState.authenticating());
    final result = await _repository.refreshSession();
    emit(
      result.when(
        success: AuthState.authenticated,
        failure: (failure) => failure is CacheFailure
            ? const AuthState.guest()
            : AuthState.failure(failure),
      ),
    );
  }

  Future<void> _onLogout(AuthLoggedOut event, Emitter<AuthState> emit) async {
    // Le repository efface les tokens localement avant l'appel réseau :
    // on passe en invité même si la révocation distante échoue.
    await _repository.logout();
    emit(const AuthState.guest());
  }

  Future<void> _onSessionExpired(
    AuthSessionExpired event,
    Emitter<AuthState> emit,
  ) async {
    // Même garantie que le logout, mais sans dépendre d'un appel réseau :
    // une session expirée doit TOUJOURS finir en invité, sinon le guard du
    // routeur renvoie l'utilisateur de /login vers l'écran qui a échoué.
    try {
      await _repository.logout();
    } on Object {
      // Stockage indisponible : l'état mémoire reste la source de vérité.
    }
    if (!emit.isDone) emit(const AuthState.guest());
  }
}
