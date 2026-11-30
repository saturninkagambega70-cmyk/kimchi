import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import 'package:kimchi_client/app/shell_cubit.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/core/i18n/locale_cubit.dart';
import 'package:kimchi_client/core/i18n/locale_storage.dart';
import 'package:kimchi_client/features/account/data/profile_storage.dart';
import 'package:kimchi_client/features/account/domain/entities/address.dart';
import 'package:kimchi_client/features/account/domain/repositories/address_repository.dart';
import 'package:kimchi_client/features/account/presentation/bloc/account_bloc.dart';
import 'package:kimchi_client/features/account/presentation/bloc/account_state.dart';
import 'package:kimchi_client/features/auth/domain/entities/auth_session.dart';
import 'package:kimchi_client/features/auth/domain/repositories/auth_repository.dart';
import 'package:kimchi_client/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:kimchi_client/features/auth/presentation/bloc/auth_state.dart';
import 'package:kimchi_client/features/auth/presentation/widgets/phone_verification_observer.dart';
import 'package:kimchi_client/features/cart/data/cart_storage.dart';
import 'package:kimchi_client/features/cart/presentation/bloc/cart_cubit.dart';
import 'package:kimchi_client/features/catalog/presentation/bloc/catalog_bloc.dart';
import 'package:kimchi_client/features/catalog/presentation/bloc/search_bloc.dart';
import 'package:kimchi_client/features/catalog/presentation/bloc/zone_cubit.dart';
import 'package:kimchi_client/features/checkout/presentation/bloc/delivery_cubit.dart';
import 'package:kimchi_client/features/favorites/domain/entities/favorite.dart';
import 'package:kimchi_client/features/favorites/domain/repositories/favorites_repository.dart';
import 'package:kimchi_client/features/favorites/presentation/bloc/favorites_bloc.dart';
import 'package:kimchi_client/features/orders/domain/entities/order.dart';
import 'package:kimchi_client/features/orders/domain/repositories/orders_repository.dart';
import 'package:kimchi_client/features/orders/presentation/bloc/checkout_bloc.dart';
import 'package:kimchi_client/features/orders/presentation/bloc/orders_bloc.dart';
import 'package:kimchi_client/features/restaurant/presentation/bloc/item_bloc.dart';
import 'package:kimchi_client/features/restaurant/presentation/bloc/restaurant_bloc.dart';
import 'package:kimchi_client/features/restaurant/presentation/bloc/review_cubit.dart';

import 'fixtures.dart';

/// Fakes partagés par les tests widget historiques : ils parlent le même
/// langage que l'API (Result/Failure) sans Dio ni plugin natif.

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository(this._session);

  final AuthSession? _session;

  @override
  Future<Result<AuthSession, Failure>> login({
    required String email,
    required String password,
  }) async => _session == null
      ? const FailureResult<AuthSession, Failure>(
          ServerFailure('session indisponible', statusCode: 401),
        )
      : Success<AuthSession, Failure>(_session);

  @override
  Future<Result<AuthSession, Failure>> register({
    required String name,
    required String email,
    required String password,
    String? phone,
    AuthRole role = AuthRole.customer,
  }) => login(email: email, password: password);

  @override
  Future<Result<AuthSession?, Failure>> restoreSession() async =>
      Success<AuthSession?, Failure>(_session);

  @override
  Future<Result<AuthSession, Failure>> refreshSession() =>
      login(email: '', password: '');

  @override
  Future<Result<bool, Failure>> logout() async =>
      const Success<bool, Failure>(true);
}

class InMemoryFavoritesRepository implements FavoritesRepository {
  InMemoryFavoritesRepository({Iterable<FavoriteTarget> initial = const []})
    : _favorites = <Favorite>{
        for (final target in initial) Favorite(id: target.key, target: target),
      };

  final Set<Favorite> _favorites;

  @override
  Future<Result<List<Favorite>, Failure>> load() async =>
      Success<List<Favorite>, Failure>(_favorites.toList());

  @override
  Future<Result<Favorite, Failure>> add(FavoriteTarget target) async {
    final favorite = Favorite(id: target.key, target: target);
    _favorites.add(favorite);
    return Success<Favorite, Failure>(favorite);
  }

  @override
  Future<Result<void, Failure>> remove(FavoriteTarget target) async {
    _favorites.removeWhere((f) => f.target == target);
    return const Success<void, Failure>(null);
  }
}

class InMemoryAddressRepository implements AddressRepository {
  InMemoryAddressRepository({Iterable<Address> initial = const []})
    : _addresses = List<Address>.of(initial);

  final List<Address> _addresses;

  @override
  Future<Result<List<Address>, Failure>> list() async =>
      Success<List<Address>, Failure>(List.unmodifiable(_addresses));

  @override
  Future<Result<Address, Failure>> create(AddressInput input) async {
    final address = Address(
      id: 'local-${_addresses.length + 1}',
      label: input.label,
      line: input.line,
      zoneId: input.zoneId,
      lat: input.lat,
      lng: input.lng,
    );
    _addresses.add(address);
    return Success<Address, Failure>(address);
  }

  @override
  Future<Result<Address, Failure>> update(Address address) async {
    final index = _addresses.indexWhere((a) => a.id == address.id);
    if (index >= 0) _addresses[index] = address;
    return Success<Address, Failure>(address);
  }

  @override
  Future<Result<void, Failure>> remove(String id) async {
    _addresses.removeWhere((a) => a.id == id);
    return const Success<void, Failure>(null);
  }
}

class EmptyOrdersRepository implements OrdersRepository {
  @override
  Future<Result<Order, Failure>> createOrder(CreateOrderInput input) async =>
      const FailureResult<Order, Failure>(
        ServerFailure('création désactivée en test', statusCode: 501),
      );

  @override
  Future<Result<OrderPage, Failure>> listOrders({
    int page = 1,
    int limit = 20,
  }) async => Success<OrderPage, Failure>(
    OrderPage(items: const <Order>[], page: page, limit: limit, total: 0),
  );

  @override
  Future<Result<Order, Failure>> orderDetail(String orderId) async =>
      const FailureResult<Order, Failure>(
        ServerFailure('détail désactivé en test', statusCode: 501),
      );

  @override
  Future<Result<Order, Failure>> cancelOrder(
    String orderId, {
    String? reason,
  }) async => const FailureResult<Order, Failure>(
    ServerFailure('annulation désactivée en test', statusCode: 501),
  );

  @override
  Future<Result<Order, Failure>> rateOrder(
    String orderId, {
    required int score,
    String? comment,
  }) async => const FailureResult<Order, Failure>(
    ServerFailure('notation désactivée en test', statusCode: 501),
  );

  @override
  Future<Result<GuestCheckoutResult, Failure>> createGuestOrder(
    CreateOrderInput input,
  ) async => const FailureResult<GuestCheckoutResult, Failure>(
    ServerFailure('commande invitée désactivée en test', statusCode: 501),
  );

  @override
  Future<Result<Order, Failure>> guestOrderDetail(
    String orderId,
    String accessToken,
  ) async => const FailureResult<Order, Failure>(
    ServerFailure('détail invité désactivé en test', statusCode: 501),
  );

  @override
  Future<Result<Order, Failure>> guestCancelOrder(
    String orderId,
    String accessToken, {
    String? reason,
  }) async => const FailureResult<Order, Failure>(
    ServerFailure('annulation invitée désactivée en test', statusCode: 501),
  );

  @override
  Future<Result<int, Failure>> claimGuestOrders(List<String> tokens) async =>
      const Success<int, Failure>(0);
}

class TestAuthBloc extends AuthBloc {
  TestAuthBloc(AuthSession? session)
    : super(authRepository: FakeAuthRepository(session)) {
    emit(
      session == null
          ? const AuthState.guest()
          : AuthState.authenticated(session),
    );
  }
}

class TestFavoritesBloc extends FavoritesBloc {
  TestFavoritesBloc({
    Iterable<FavoriteTarget> initial = const [],
    Set<String>? initialRestaurantIds,
    Set<String>? initialDishIds,
  }) : super(repository: InMemoryFavoritesRepository(initial: initial)) {
    emit(
      FavoritesState(
        status: FavoritesStatus.content,
        restaurantIds: initialRestaurantIds ?? const <String>{},
        dishIds: initialDishIds ?? const <String>{},
      ),
    );
  }
}

class TestAccountBloc extends AccountBloc {
  TestAccountBloc({
    AuthUser? user,
    String? displayName,
    Iterable<Address> addresses = const [],
  }) : super(
         addresses: InMemoryAddressRepository(initial: addresses),
         profile: InMemoryProfileStorage(displayName),
       ) {
    emit(
      AccountState(
        status: AccountStatus.content,
        user: user,
        displayName: displayName,
        addresses: List<Address>.of(addresses),
      ),
    );
  }
}

class TestOrdersBloc extends OrdersBloc {
  TestOrdersBloc()
    : super(
        repository: EmptyOrdersRepository(),
        pollInterval: const Duration(minutes: 10),
      ) {
    emit(const OrdersState(status: OrdersStatus.content));
  }
}

/// Mounte tous les blocs partagés autour d'un écran, sans Provider ni AppState.
class AppHarness {
  AppHarness({
    AuthUser? user,
    AuthBloc? auth,
    OrdersBloc? orders,
    CheckoutBloc? checkout,
    CartCubit? cart,
    CatalogBloc? catalogBloc,
    Iterable<FavoriteTarget> favorites = const [],
    Iterable<Address> addresses = const [],
    String? displayName,
    LocaleCubit? locale,
  }) : cart = cart ?? CartCubit(storage: InMemoryCartStorage()),
       locale = locale ?? LocaleCubit(storage: InMemoryLocaleStorage()),
       auth =
           auth ??
           TestAuthBloc(
             user == null
                 ? null
                 : AuthSession(
                     user: user,
                     tokens: const AuthTokens(
                       accessToken: 'test-access',
                       refreshToken: 'test-refresh',
                     ),
                   ),
           ),
       favoritesBloc = TestFavoritesBloc(initial: favorites),
       account = TestAccountBloc(
         user: user,
         displayName: displayName,
         addresses: addresses,
       ),
       orders = orders ?? TestOrdersBloc(),
       checkout = checkout ?? CheckoutBloc(repository: EmptyOrdersRepository()),
       catalog =
           catalogBloc ?? CatalogBloc(repository: FakeCatalogRepository());

  final ShellCubit shell = ShellCubit();
  final CartCubit cart;
  final LocaleCubit locale;
  final CatalogBloc catalog;
  final DeliveryCubit delivery = DeliveryCubit();
  final AuthBloc auth;
  final FavoritesBloc favoritesBloc;
  final AccountBloc account;
  final OrdersBloc orders;
  final CheckoutBloc checkout;
  final ReviewCubit reviews = ReviewCubit();

  bool _shellRegistered = false;

  /// `openTab()` tombe sur get_it quand il n'y a pas de go_router : on
  /// enregistre exactement le Cubit monté par le test.
  void registerGlobals() {
    if (GetIt.instance.isRegistered<ShellCubit>()) return;
    GetIt.instance.registerLazySingleton<ShellCubit>(() => shell);
    _shellRegistered = true;
  }

  Widget wrap(
    Widget child, {
    String restaurantId = 'rest_chez_awa',
    bool featureFixtures = true,
  }) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<ShellCubit>.value(value: shell),
        BlocProvider<LocaleCubit>.value(value: locale),
        BlocProvider<CartCubit>.value(value: cart),
        BlocProvider<DeliveryCubit>.value(value: delivery),
        BlocProvider<AuthBloc>.value(value: auth),
        BlocProvider<FavoritesBloc>.value(value: favoritesBloc),
        BlocProvider<AccountBloc>.value(value: account),
        BlocProvider<OrdersBloc>.value(value: orders),
        BlocProvider<CheckoutBloc>.value(value: checkout),
        BlocProvider<ReviewCubit>.value(value: reviews),
        BlocProvider<CatalogBloc>.value(value: catalog),
        if (featureFixtures) ...[
          BlocProvider<SearchBloc>(
            create: (_) => SearchBloc(repository: FakeCatalogRepository()),
          ),
          BlocProvider<ZoneCubit>(
            create: (_) => ZoneCubit(repository: FakeCatalogRepository()),
          ),
          BlocProvider<RestaurantBloc>(
            create: (_) =>
                RestaurantBloc(repository: FakeRestaurantRepository())
                  ..add(RestaurantOpened(restaurantId)),
          ),
          BlocProvider<ItemBloc>(
            create: (_) => ItemBloc(repository: FakeRestaurantRepository()),
          ),
        ],
      ],
      child: PhoneVerificationObserver(child: child),
    );
  }

  /// Libère uniquement le singleton global. Les blocs sont laissés au
  /// framework de test : les fermer alors qu'ils sont encore montés dans
  /// l'arbre peut bloquer `Bloc.close()` (emitter attaché), et chaque test
  /// de toute façon sa propre instance.
  Future<void> dispose() async {
    if (_shellRegistered && GetIt.instance.isRegistered<ShellCubit>()) {
      await GetIt.instance.unregister<ShellCubit>();
    }
  }
}

/// Petit raccourci pour les tests qui n'ont besoin d'aucun état personnalisé.
Widget withAppBlocs(
  Widget child, {
  AuthUser? user,
  AuthBloc? auth,
  OrdersBloc? orders,
  CheckoutBloc? checkout,
  CartCubit? cart,
  Iterable<FavoriteTarget> favorites = const [],
  Iterable<Address> addresses = const [],
  String restaurantId = 'rest_chez_awa',
  bool featureFixtures = true,
  AppHarness? Function(AppHarness harness)? onHarness,
}) {
  final harness = AppHarness(
    user: user,
    auth: auth,
    orders: orders,
    checkout: checkout,
    cart: cart,
    favorites: favorites,
    addresses: addresses,
  );
  onHarness?.call(harness);
  harness.registerGlobals();
  return harness.wrap(
    child,
    restaurantId: restaurantId,
    featureFixtures: featureFixtures,
  );
}
