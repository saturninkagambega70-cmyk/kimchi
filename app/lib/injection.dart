import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/shell_cubit.dart';
import 'core/i18n/locale_cubit.dart';
import 'core/i18n/locale_storage.dart';
import 'core/location/geolocator_location_service.dart';
import 'core/location/location_service.dart';
import 'core/network/api_client.dart';
import 'core/network/token_storage.dart';
import 'features/account/data/address_local_storage.dart';
import 'features/account/data/address_remote_data_source.dart';
import 'features/account/data/address_repository_impl.dart';
import 'features/account/data/profile_storage.dart';
import 'features/account/domain/repositories/address_repository.dart';
import 'features/account/presentation/bloc/account_bloc.dart';
import 'features/admin/data/admin_remote_data_source.dart';
import 'features/admin/data/admin_repository_impl.dart';
import 'features/admin/domain/repositories/admin_repository.dart';
import 'features/admin/presentation/bloc/admin_bloc.dart';
import 'features/auth/data/auth_remote_data_source.dart';
import 'features/auth/data/auth_repository_impl.dart';
import 'features/auth/domain/repositories/auth_repository.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/auth/presentation/bloc/auth_state.dart';
import 'features/auth/presentation/bloc/auth_event.dart';
import 'features/catalog/data/catalog_cache.dart';
import 'features/catalog/data/catalog_remote_data_source.dart';
import 'features/catalog/data/catalog_repository_impl.dart';
import 'features/catalog/domain/repositories/catalog_repository.dart';
import 'features/catalog/presentation/bloc/catalog_bloc.dart';
import 'features/catalog/presentation/bloc/search_bloc.dart';
import 'features/catalog/presentation/bloc/zone_cubit.dart';
import 'features/cart/data/cart_storage.dart';
import 'features/cart/domain/repositories/cart_storage.dart';
import 'features/cart/presentation/bloc/cart_cubit.dart';
import 'features/checkout/presentation/bloc/delivery_cubit.dart';
import 'features/favorites/data/favorites_local_storage.dart';
import 'features/favorites/data/favorites_remote_data_source.dart';
import 'features/favorites/data/favorites_repository_impl.dart';
import 'features/favorites/domain/repositories/favorites_repository.dart';
import 'features/favorites/presentation/bloc/favorites_bloc.dart';
import 'features/partner/data/partner_remote_data_source.dart';
import 'features/partner/data/partner_repository_impl.dart';
import 'features/partner/domain/repositories/partner_repository.dart';
import 'features/partner/presentation/bloc/partner_cubit.dart';
import 'features/onboarding/data/onboarding_storage.dart';
import 'features/onboarding/presentation/bloc/onboarding_cubit.dart';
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
import 'features/restaurant/presentation/bloc/review_cubit.dart';
import 'features/restaurant_space/data/restaurant_space_remote_data_source.dart';
import 'features/restaurant_space/data/restaurant_space_repository_impl.dart';
import 'features/restaurant_space/domain/repositories/restaurant_space_repository.dart';
import 'features/restaurant_space/presentation/bloc/restaurant_menu_bloc.dart';
import 'features/restaurant_space/presentation/bloc/restaurant_space_bloc.dart';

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
  LocationService? locationService,
}) async {
  if (sl.isRegistered<AuthRepository>()) return;

  final storage = tokenStorage ?? SecureTokenStorage();
  final api = ApiClient(
    tokenStorage: storage,
    baseUrl: baseUrl,
    httpClientAdapter: httpClientAdapter,
  );
  final prefs = await _sharedPreferences();
  final cache = catalogCache ?? await _defaultCatalogCache(prefs);
  final cart = cartStorage ?? await _defaultCartStorage(prefs);
  final onboarding = _defaultOnboardingStorage(prefs);
  final favoritesLocal = _defaultFavoritesStorage(prefs);
  final addressesLocal = _defaultAddressStorage(prefs);
  final profile = _defaultProfileStorage(prefs);
  final localeStorage = _defaultLocaleStorage(prefs);

  sl
    ..registerLazySingleton<TokenStorage>(() => storage)
    ..registerLazySingleton<ApiClient>(() => api)
    ..registerLazySingleton<CatalogCache>(() => cache)
    ..registerLazySingleton<CartStorage>(() => cart)
    ..registerLazySingleton<LocationService>(
      () => locationService ?? const GeolocatorLocationService(),
    )
    ..registerLazySingleton<OnboardingStorage>(() => onboarding)
    ..registerLazySingleton<FavoritesLocalStorage>(() => favoritesLocal)
    ..registerLazySingleton<AddressLocalStorage>(() => addressesLocal)
    ..registerLazySingleton<LocaleStorage>(() => localeStorage)
    // Langue courante : lue au demarrage, persistee a chaque changement.
    ..registerLazySingleton<LocaleCubit>(
      () => LocaleCubit(storage: sl<LocaleStorage>()),
    )
    // État d'UI partagé par le shell et les écrans : aucune logique métier.
    ..registerLazySingleton<ShellCubit>(ShellCubit.new)
    ..registerLazySingleton<DeliveryCubit>(DeliveryCubit.new)
    ..registerLazySingleton<ReviewCubit>(ReviewCubit.new)
    ..registerLazySingleton<OnboardingCubit>(
      () => OnboardingCubit(storage: sl<OnboardingStorage>()),
    )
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
    // Favoris partagés : les coeurs et l'écran Favoris voient le même état.
    ..registerLazySingleton<FavoritesRemoteDataSource>(
      () => FavoritesRemoteDataSource(sl<ApiClient>()),
    )
    ..registerLazySingleton<FavoritesRepository>(
      () => FavoritesRepositoryImpl(
        sl<FavoritesRemoteDataSource>(),
        sl<FavoritesLocalStorage>(),
        sl<TokenStorage>(),
      ),
    )
    ..registerLazySingleton<FavoritesBloc>(
      () => FavoritesBloc(repository: sl<FavoritesRepository>()),
    )
    // Profil + adresses (invité = local, connecté = API).
    ..registerLazySingleton<AddressRemoteDataSource>(
      () => AddressRemoteDataSource(sl<ApiClient>()),
    )
    ..registerLazySingleton<AddressRepository>(
      () => AddressRepositoryImpl.named(
        remote: sl<AddressRemoteDataSource>(),
        local: sl<AddressLocalStorage>(),
        tokens: sl<TokenStorage>(),
      ),
    )
    ..registerLazySingleton<ProfileStorage>(() => profile)
    ..registerLazySingleton<AccountBloc>(
      () => AccountBloc(
        addresses: sl<AddressRepository>(),
        profile: sl<ProfileStorage>(),
        onSignedOut: () => sl<AuthBloc>().add(const AuthLoggedOut()),
      ),
    )
    // Espaces métier (créés par route, jamais au démarrage).
    ..registerLazySingleton<RestaurantSpaceRemoteDataSource>(
      () => RestaurantSpaceRemoteDataSource(sl<ApiClient>()),
    )
    ..registerLazySingleton<RestaurantSpaceRepository>(
      () =>
          RestaurantSpaceRepositoryImpl(sl<RestaurantSpaceRemoteDataSource>()),
    )
    ..registerFactory<RestaurantSpaceBloc>(
      () => RestaurantSpaceBloc(repository: sl<RestaurantSpaceRepository>()),
    )
    ..registerFactory<RestaurantMenuBloc>(
      () => RestaurantMenuBloc(repository: sl<RestaurantSpaceRepository>()),
    )
    ..registerLazySingleton<AdminRemoteDataSource>(
      () => AdminRemoteDataSource(sl<ApiClient>()),
    )
    ..registerLazySingleton<AdminRepository>(
      () => AdminRepositoryImpl(sl<AdminRemoteDataSource>()),
    )
    ..registerFactory<AdminBloc>(
      () => AdminBloc(repository: sl<AdminRepository>()),
    )
    // Demande « devenir restaurateur » (créée par l'écran partenaire).
    ..registerLazySingleton<PartnerRemoteDataSource>(
      () => PartnerRemoteDataSource(sl<ApiClient>()),
    )
    ..registerLazySingleton<PartnerRepository>(
      () => PartnerRepositoryImpl(sl<PartnerRemoteDataSource>()),
    )
    ..registerFactory<PartnerCubit>(
      () => PartnerCubit(repository: sl<PartnerRepository>()),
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
      return OrdersRepositoryImpl(
        sl<OrdersRemoteDataSource>(),
        tokenStorage: sl<TokenStorage>(),
      );
    })
    ..registerFactory<CheckoutBloc>(
      () => CheckoutBloc(repository: sl<OrdersRepository>()),
    )
    ..registerFactory<OrdersBloc>(
      () => OrdersBloc(
        repository: sl<OrdersRepository>(),
        // Un invité ne doit jamais déclencher GET /orders (401 garanti).
        // Pendant la restauration (`unknown`) on laisse le refresh tenter :
        // le token persisté peut encore être valide.
        isAuthenticated: () {
          final status = sl<AuthBloc>().state.status;
          return status != AuthStatus.guest && status != AuthStatus.failure;
        },
        onSessionExpired: () => sl<AuthBloc>().add(const AuthSessionExpired()),
      ),
    )
    ..registerFactory<OrderDetailBloc>(
      () => OrderDetailBloc(repository: sl<OrdersRepository>()),
    );
}

/// Récupère les commandes invitées après une connexion/inscription réussie.
/// Best-effort : un échec réseau ne doit jamais bloquer l'authentification,
/// les jetons restent stockés pour une tentative ultérieure.
Future<void> claimGuestOrdersAfterAuth() async {
  if (!sl.isRegistered<TokenStorage>() ||
      !sl.isRegistered<OrdersRepository>()) {
    return;
  }
  try {
    final tokens = await sl<TokenStorage>().readGuestOrderTokens();
    if (tokens.isEmpty) return;
    await sl<OrdersRepository>().claimGuestOrders(tokens.values.toList());
  } on Object {
    // Le dashboard affichera les commandes au prochain refresh si besoin.
  }
}

Future<SharedPreferences?> _sharedPreferences() async {
  try {
    return await SharedPreferences.getInstance();
  } on Object {
    return null;
  }
}

Future<CatalogCache> _defaultCatalogCache(SharedPreferences? prefs) async {
  if (prefs != null) return SharedPreferencesCatalogCache(prefs);
  return InMemoryCatalogCache();
}

Future<CartStorage> _defaultCartStorage(SharedPreferences? prefs) async {
  if (prefs != null) return SharedPreferencesCartStorage(prefs);
  return InMemoryCartStorage();
}

OnboardingStorage _defaultOnboardingStorage(SharedPreferences? prefs) =>
    prefs != null
    ? SharedPreferencesOnboardingStorage(prefs)
    : InMemoryOnboardingStorage();

FavoritesLocalStorage _defaultFavoritesStorage(SharedPreferences? prefs) =>
    prefs != null
    ? SharedPreferencesFavoritesStorage(prefs)
    : InMemoryFavoritesStorage();

AddressLocalStorage _defaultAddressStorage(SharedPreferences? prefs) =>
    prefs != null
    ? SharedPreferencesAddressLocalStorage(prefs)
    : InMemoryAddressLocalStorage();

ProfileStorage _defaultProfileStorage(SharedPreferences? prefs) => prefs != null
    ? SharedPreferencesProfileStorage(prefs)
    : InMemoryProfileStorage();

LocaleStorage _defaultLocaleStorage(SharedPreferences? prefs) => prefs != null
    ? SharedPreferencesLocaleStorage(prefs)
    : InMemoryLocaleStorage();

Future<void> resetDependencies() => sl.reset();
