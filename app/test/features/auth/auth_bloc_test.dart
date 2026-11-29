import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/features/auth/domain/entities/auth_session.dart';
import 'package:kimchi_client/features/auth/domain/repositories/auth_repository.dart';
import 'package:kimchi_client/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:kimchi_client/features/auth/presentation/bloc/auth_event.dart';
import 'package:kimchi_client/features/auth/presentation/bloc/auth_state.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

const _session = AuthSession(
  user: AuthUser(
    id: 'user_1',
    email: 'awa@example.com',
    name: 'Awa',
    role: AuthRole.customer,
  ),
  tokens: AuthTokens(accessToken: 'access', refreshToken: 'refresh'),
);

void main() {
  late MockAuthRepository repository;

  setUpAll(() {
    registerFallbackValue(AuthRole.customer);
  });

  setUp(() => repository = MockAuthRepository());

  blocTest<AuthBloc, AuthState>(
    'login succès : authenticating puis authenticated avec le profil renvoyé',
    build: () {
      when(
        () => repository.login(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async => const Success<AuthSession, Failure>(_session));
      return AuthBloc(authRepository: repository);
    },
    act: (bloc) => bloc.add(
      const AuthLoginSubmitted(email: 'awa@example.com', password: 'secret123'),
    ),
    expect: () => [
      const AuthState.authenticating(),
      AuthState.authenticated(_session),
    ],
    verify: (_) {
      verify(
        () => repository.login(email: 'awa@example.com', password: 'secret123'),
      ).called(1);
    },
  );

  blocTest<AuthBloc, AuthState>(
    'login échec 401 : authenticating puis failure (retry possible)',
    build: () {
      when(
        () => repository.login(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer(
        (_) async => FailureResult<AuthSession, Failure>(
          const AuthFailure('Email ou mot de passe incorrect'),
        ),
      );
      return AuthBloc(authRepository: repository);
    },
    act: (bloc) => bloc.add(
      const AuthLoginSubmitted(email: 'awa@example.com', password: 'mauvais'),
    ),
    expect: () => [
      const AuthState.authenticating(),
      isA<AuthState>()
          .having((s) => s.status, 'status', AuthStatus.failure)
          .having((s) => s.failure, 'failure', isA<AuthFailure>()),
    ],
  );

  blocTest<AuthBloc, AuthState>(
    'register succès : role customer transmis au repository',
    build: () {
      when(
        () => repository.register(
          name: any(named: 'name'),
          email: any(named: 'email'),
          password: any(named: 'password'),
          phone: any(named: 'phone'),
          role: any(named: 'role'),
        ),
      ).thenAnswer((_) async => const Success<AuthSession, Failure>(_session));
      return AuthBloc(authRepository: repository);
    },
    act: (bloc) => bloc.add(
      const AuthRegisterSubmitted(
        name: 'Awa',
        email: 'awa@example.com',
        password: 'secret123',
      ),
    ),
    expect: () => [
      const AuthState.authenticating(),
      AuthState.authenticated(_session),
    ],
    verify: (_) {
      verify(
        () => repository.register(
          name: 'Awa',
          email: 'awa@example.com',
          password: 'secret123',
          phone: null,
          role: AuthRole.customer,
        ),
      ).called(1);
    },
  );

  blocTest<AuthBloc, AuthState>(
    'register échec 422 : erreurs par champ conservées dans le state',
    build: () {
      when(
        () => repository.register(
          name: any(named: 'name'),
          email: any(named: 'email'),
          password: any(named: 'password'),
          phone: any(named: 'phone'),
          role: any(named: 'role'),
        ),
      ).thenAnswer(
        (_) async => FailureResult<AuthSession, Failure>(
          const ServerFailure(
            'Validation échouée',
            statusCode: 422,
            code: 'validation',
            fieldErrors: [FieldError('email', 'Email invalide')],
          ),
        ),
      );
      return AuthBloc(authRepository: repository);
    },
    act: (bloc) => bloc.add(
      const AuthRegisterSubmitted(
        name: 'Awa',
        email: 'pas-un-email',
        password: 'secret123',
      ),
    ),
    expect: () => [
      const AuthState.authenticating(),
      isA<AuthState>().having(
        (s) => s.failure,
        'failure',
        isA<ServerFailure>(),
      ),
    ],
  );

  blocTest<AuthBloc, AuthState>(
    'AuthStarted sans session persistée : guest (pas d’erreur bloquante)',
    build: () {
      when(
        () => repository.restoreSession(),
      ).thenAnswer((_) async => const Success<AuthSession?, Failure>(null));
      return AuthBloc(authRepository: repository);
    },
    act: (bloc) => bloc.add(const AuthStarted()),
    expect: () => [const AuthState.authenticating(), const AuthState.guest()],
  );

  blocTest<AuthBloc, AuthState>(
    'AuthStarted avec session restaurée : authenticated',
    build: () {
      when(
        () => repository.restoreSession(),
      ).thenAnswer((_) async => const Success<AuthSession?, Failure>(_session));
      return AuthBloc(authRepository: repository);
    },
    act: (bloc) => bloc.add(const AuthStarted()),
    expect: () => [
      const AuthState.authenticating(),
      AuthState.authenticated(_session),
    ],
  );

  blocTest<AuthBloc, AuthState>(
    'logout : guest même si la révocation distante échoue',
    build: () {
      when(
        () => repository.logout(),
      ).thenAnswer((_) async => const Success<bool, Failure>(false));
      return AuthBloc(authRepository: repository);
    },
    act: (bloc) => bloc.add(const AuthLoggedOut()),
    expect: () => [const AuthState.guest()],
    verify: (_) => verify(() => repository.logout()).called(1),
  );

  blocTest<AuthBloc, AuthState>(
    'session expirée 401 : guest immédiat même si le stockage échoue',
    build: () {
      when(
        () => repository.logout(),
      ).thenThrow(const CacheFailure(message: 'stockage indisponible'));
      return AuthBloc(authRepository: repository);
    },
    seed: () => AuthState.authenticated(_session),
    act: (bloc) => bloc.add(const AuthSessionExpired()),
    expect: () => [const AuthState.guest()],
    verify: (_) => verify(() => repository.logout()).called(1),
  );
}
