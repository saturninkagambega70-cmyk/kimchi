import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

import 'core/network/api_client.dart';
import 'core/network/token_storage.dart';
import 'features/auth/data/auth_remote_data_source.dart';
import 'features/auth/data/auth_repository_impl.dart';
import 'features/auth/domain/repositories/auth_repository.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';

/// Composition root unique. Les écrans reçoivent leurs blocs via `BlocProvider`
/// (qui les ferme), tandis que les singletons (ApiClient, repository) vivent
/// toute la session.
final GetIt sl = GetIt.instance;

/// Idempotent : hot-reload et tests peuvent l'appeler plusieurs fois.
/// [tokenStorage] / [baseUrl] / [httpClientAdapter] sont injectables pour
/// les tests (aucun plugin natif, aucune vraie requête réseau).
Future<void> configureDependencies({
  TokenStorage? tokenStorage,
  String? baseUrl,
  HttpClientAdapter? httpClientAdapter,
}) async {
  if (sl.isRegistered<AuthRepository>()) return;

  final storage = tokenStorage ?? SecureTokenStorage();
  final api = ApiClient(
    tokenStorage: storage,
    baseUrl: baseUrl,
    httpClientAdapter: httpClientAdapter,
  );

  sl
    ..registerLazySingleton<TokenStorage>(() => storage)
    ..registerLazySingleton<ApiClient>(() => api)
    ..registerLazySingleton<AuthRemoteDataSource>(
      () => AuthRemoteDataSource(sl<ApiClient>()),
    )
    ..registerLazySingleton<AuthRepository>(
      () => AuthRepositoryImpl(sl<AuthRemoteDataSource>(), sl<TokenStorage>()),
    )
    ..registerFactory<AuthBloc>(
      () => AuthBloc(authRepository: sl<AuthRepository>()),
    );
}

Future<void> resetDependencies() => sl.reset();
