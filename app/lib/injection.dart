import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/network/api_client.dart';
import 'core/network/token_storage.dart';
import 'features/auth/data/auth_remote_data_source.dart';
import 'features/auth/data/auth_repository_impl.dart';
import 'features/auth/domain/repositories/auth_repository.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/catalog/data/catalog_cache.dart';
import 'features/catalog/data/catalog_remote_data_source.dart';
import 'features/catalog/data/catalog_repository_impl.dart';
import 'features/catalog/domain/repositories/catalog_repository.dart';
import 'features/catalog/presentation/bloc/catalog_bloc.dart';
import 'features/catalog/presentation/bloc/search_bloc.dart';
import 'features/cart/data/cart_storage.dart';
import 'features/cart/domain/repositories/cart_storage.dart';
import 'features/cart/presentation/bloc/cart_cubit.dart';
import 'features/catalog/presentation/bloc/zone_cubit.dart';
import 'features/orders/data/orders_remote_data_source.dart';
import 'features/orders/data/orders_repository_impl.dart';
import 'features/orders/domain/repositories/orders_repository.dart';
import 'features/orders/presentation/bloc/checkout_bloc.dart';
import 'features/orders/presentation/bloc/order_detail_bloc.dart';
import 'features/orders/presentation/bloc/orders_bloc.dart';
import 'features/restaurant/data/restaurant_remote_data_source.dart';
import 'features/restaurant/data/restaurant_repository_impl.dart';
import 'features/restaurant/domain/repositories/restaurant_repository.dart';
import 'features/restaurant/presentation/bloc/item_bloc.dart';
import 'features/restaurant/presentation/bloc/restaurant_bloc.dart';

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
  CatalogRepository? catalogRepository,
  RestaurantRepository? restaurantRepository,
  CatalogCache? catalogCache,
  CartStorage? cartStorage,
  OrdersRepository? ordersRepository,
}) async {
  if (sl.isRegistered<AuthRepository>()) return;

  final storage = tokenStorage ?? SecureTokenStorage();
  final api = ApiClient(
    tokenStorage: storage,
    baseUrl: baseUrl,
    httpClientAdapter: httpClientAdapter,
  );
  final cache = catalogCache ?? await _defaultCatalogCache();
  final cart = cartStorage ?? await _defaultCartStorage();

  sl
    ..registerLazySingleton<TokenStorage>(() => storage)
    ..registerLazySingleton<ApiClient>(() => api)
    ..registerLazySingleton<CatalogCache>(() => cache)
    ..registerLazySingleton<CartStorage>(() => cart)
    ..registerLazySingleton<CartCubit>(() => CartCubit(storage: cart))
    ..registerLazySingleton<AuthRemoteDataSource>(
      () => AuthRemoteDataSource(sl<ApiClient>()),
    )
    ..registerLazySingleton<AuthRepository>(
      () => AuthRepositoryImpl(sl<AuthRemoteDataSource>(), sl<TokenStorage>()),
    )
    ..registerLazySingleton<CatalogRemoteDataSource>(
      () => CatalogRemoteDataSource(sl<ApiClient>()),
    )
    ..registerLazySingleton<CatalogRepository>(() {
      final injected = catalogRepository;
      if (injected != null) return injected;
      return CatalogRepositoryImpl(
        sl<CatalogRemoteDataSource>(),
        sl<CatalogCache>(),
      );
    })
    ..registerLazySingleton<RestaurantRemoteDataSource>(
      () => RestaurantRemoteDataSource(sl<ApiClient>()),
    )
    ..registerLazySingleton<RestaurantRepository>(() {
      final injected = restaurantRepository;
      if (injected != null) return injected;
      return RestaurantRepositoryImpl(sl<RestaurantRemoteDataSource>());
    })
    // Instance unique : le routeur lit son état pour le guard auth, les
    // écrans se contentent de lui envoyer des événements.
    ..registerLazySingleton<AuthBloc>(
      () => AuthBloc(authRepository: sl<AuthRepository>()),
    )
    ..registerFactory<CatalogBloc>(
      () => CatalogBloc(repository: sl<CatalogRepository>()),
    )
    ..registerFactory<SearchBloc>(
      () => SearchBloc(repository: sl<CatalogRepository>()),
    )
    ..registerFactory<ZoneCubit>(
      () => ZoneCubit(repository: sl<CatalogRepository>()),
    )
    ..registerFactory<RestaurantBloc>(
      () => RestaurantBloc(repository: sl<RestaurantRepository>()),
    )
    ..registerFactory<ItemBloc>(
      () => ItemBloc(repository: sl<RestaurantRepository>()),
    )
    ..registerLazySingleton<OrdersRemoteDataSource>(
      () => OrdersRemoteDataSource(sl<ApiClient>()),
    )
    ..registerLazySingleton<OrdersRepository>(() {
      final injected = ordersRepository;
      if (injected != null) return injected;
      return OrdersRepositoryImpl(sl<OrdersRemoteDataSource>());
    })
    ..registerFactory<CheckoutBloc>(
      () => CheckoutBloc(repository: sl<OrdersRepository>()),
    )
    ..registerFactory<OrdersBloc>(
      () => OrdersBloc(repository: sl<OrdersRepository>()),
    )
    ..registerFactory<OrderDetailBloc>(
      () => OrderDetailBloc(repository: sl<OrdersRepository>()),
    );
}

Future<CatalogCache> _defaultCatalogCache() async {
  try {
    return SharedPreferencesCatalogCache(await SharedPreferences.getInstance());
  } on Object {
    return InMemoryCatalogCache();
  }
}

Future<CartStorage> _defaultCartStorage() async {
  try {
    return SharedPreferencesCartStorage(await SharedPreferences.getInstance());
  } on Object {
    return InMemoryCartStorage();
  }
}

Future<void> resetDependencies() => sl.reset();
