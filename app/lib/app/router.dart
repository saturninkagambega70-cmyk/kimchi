import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../core/layout/kimchi_layout.dart';
import '../core/theme/app_theme.dart';
import '../features/auth/domain/entities/auth_session.dart';
import '../features/auth/presentation/bloc/auth_bloc.dart';
import '../features/admin/presentation/bloc/admin_bloc.dart';
import '../features/admin/presentation/screens/admin_screen.dart';
import '../features/auth/presentation/bloc/auth_state.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/auth/presentation/screens/register_screen.dart';
import '../features/catalog/presentation/bloc/search_bloc.dart';
import '../features/catalog/presentation/bloc/search_event.dart';
import '../features/categories/presentation/screens/category_screen.dart';
import '../features/favorites/presentation/screens/favorites_screen.dart';
import '../features/home/presentation/screens/home_screen.dart';
import '../features/onboarding/presentation/screens/onboarding_flow.dart';
import '../features/onboarding/presentation/bloc/onboarding_cubit.dart';
import '../features/account/presentation/screens/account_screen.dart';
import '../features/orders/presentation/screens/orders_screen.dart';
import '../features/orders/presentation/bloc/orders_bloc.dart';
import '../features/search/presentation/screens/search_screen.dart';
import '../features/restaurant_space/presentation/bloc/restaurant_space_bloc.dart';
import '../features/restaurant_space/presentation/screens/restaurant_space_screen.dart';
import '../injection.dart';
import 'client_shell.dart';
import 'detail_pages.dart';
import 'shell_cubit.dart';

/// Router go_router de Kimchi : 5 onglets persistants (StatefulShellRoute),
/// routes de détail, et guard auth branché sur l'unique [AuthBloc].
///
/// Le guard ne bloque jamais le démarrage : tant que l'auth est `unknown`
/// ou `authenticating`, il laisse passer. Une fois la restauration terminée,
/// un invité est redirigé depuis une route protégée et un utilisateur
/// connecté quitte login/register.

final _rootNavigatorKey = GlobalKey<NavigatorState>();
final _branchKeys = List<GlobalKey<NavigatorState>>.generate(
  5,
  (_) => GlobalKey<NavigatorState>(),
);

const _branchPaths = ['/home', '/search', '/orders', '/favorites', '/account'];

/// Route de catégorie dans le shell : l'écran existant reste inchangé.
class CategoryDetailRoute extends StatelessWidget {
  const CategoryDetailRoute({super.key, required this.slug});

  final String slug;

  @override
  Widget build(BuildContext context) => CategoryScreen(slug: slug);
}

class _AuthRouterRefresh extends ChangeNotifier {
  _AuthRouterRefresh(this._bloc) {
    _subscription = _bloc.stream.listen((_) => notifyListeners());
  }

  final AuthBloc _bloc;
  StreamSubscription<AuthState>? _subscription;

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

GoRouter createAppRouter({required AuthBloc authBloc}) {
  final refresh = _AuthRouterRefresh(authBloc);
  final shell = sl<ShellCubit>();
  final onboarding = sl<OnboardingCubit>();

  String branchPath() => ShellCubit.pathOf(shell.state);

  String? redirect(BuildContext context, GoRouterState state) {
    final auth = authBloc.state;
    // Restauration en cours : on ne bloque ni le shell ni l'onboarding.
    if (authBloc.state.status == AuthStatus.unknown ||
        authBloc.state.status == AuthStatus.authenticating) {
      return null;
    }
    final location = state.matchedLocation;
    final guestOnly = location == '/login' || location == '/register';
    if (guestOnly && auth.isAuthenticated) {
      // Retour explicite demandé par l'écran appelant (/orders, /account,
      // checkout) : on ne renvoie pas systématiquement vers /home.
      final rawFrom = state.uri.queryParameters['from'];
      if (rawFrom != null && rawFrom.isNotEmpty) {
        final from = Uri.decodeComponent(rawFrom);
        if (from.startsWith('/') && !from.startsWith('//')) return from;
      }
      return '/home';
    }

    final extra = state.extra;
    final protected = extra is Map && extra['requiresAuth'] == true;
    if (protected && !auth.isAuthenticated) {
      final from = Uri.encodeComponent(location);
      return '/login?from=$from';
    }
    // Espaces métier : authz par rôle côté client, l'API reste la source de
    // vérité (un role mismatch côté serveur donne 403).
    if (location == '/restaurant-space' &&
        auth.user?.role != AuthRole.restaurant) {
      return '/account';
    }
    if (location == '/admin' && auth.user?.role != AuthRole.admin) {
      return '/account';
    }
    return null;
  }

  Widget takeover(Widget child) => ColoredBox(
    color: KimchiColors.ivory,
    child: SafeArea(
      child: KimchiContentFrame(
        backgroundColor: KimchiColors.ivory,
        child: child,
      ),
    ),
  );

  List<GoRoute> detailRoutes() => [
    GoRoute(
      path: 'restaurants/:id',
      builder: (context, state) =>
          restaurantPage(state.pathParameters['id'] ?? ''),
    ),
    GoRoute(
      path: 'categories/:slug',
      builder: (context, state) =>
          CategoryDetailRoute(slug: state.pathParameters['slug'] ?? ''),
    ),
    GoRoute(
      path: 'orders/:id',
      builder: (context, state) {
        final extra = state.extra;
        final guestToken = extra is Map ? extra['guestToken']?.toString() : null;
        return orderDetailPage(
          state.pathParameters['id'] ?? '',
          guestToken: guestToken,
        );
      },
    ),
  ];

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: onboarding.state.onboarded ? '/home' : '/onboarding',
    refreshListenable: refresh,
    redirect: redirect,
    routes: [
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingFlow(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => takeover(LoginScreen(authBloc: authBloc)),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) =>
            takeover(RegisterScreen(authBloc: authBloc)),
      ),
      GoRoute(
        path: '/restaurant-space',
        builder: (context, state) => takeover(
          BlocProvider<RestaurantSpaceBloc>(
            create: (_) => sl<RestaurantSpaceBloc>()
              ..add(
                RestaurantSpaceStarted(
                  restaurantId: authBloc.state.user?.restaurantId,
                ),
              ),
            child: const RestaurantSpaceScreen(),
          ),
        ),
      ),
      GoRoute(
        path: '/admin',
        builder: (context, state) => takeover(
          BlocProvider<AdminBloc>(
            create: (_) => sl<AdminBloc>()..add(const AdminStarted()),
            child: const AdminScreen(),
          ),
        ),
      ),
      // URL courtes : réécrites dans la branche courante pour garder le
      // même onglet actif (le web pousse la fiche restaurant dans le shell).
      GoRoute(
        path: '/restaurants/:id',
        redirect: (context, state) =>
            '${branchPath()}/restaurants/${state.pathParameters['id']}',
      ),
      GoRoute(
        path: '/items/:id',
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          final restaurantId = state.uri.queryParameters['restaurantId'];
          final fromRestaurant =
              state.uri.queryParameters['fromRestaurant'] == '1';
          return takeover(
            itemPage(
              id,
              restaurantId: restaurantId,
              fromRestaurant: fromRestaurant,
            ),
          );
        },
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            ClientShell(shell: navigationShell),
        branches: [
          for (var i = 0; i < _branchPaths.length; i++)
            StatefulShellBranch(
              navigatorKey: _branchKeys[i],
              routes: [
                GoRoute(
                  path: _branchPaths[i],
                  builder: (context, state) {
                    final zoneId = onboarding.state.zoneId;
                    switch (i) {
                      case 0:
                        // Le rail « Commander à nouveau » lit l'historique
                        // réel : HomeScreen a besoin de son OrdersBloc.
                        // CatalogBloc est fourni par KimchiApp (racine) :
                        // un seul état partagé par tous les onglets.
                        return BlocProvider<OrdersBloc>(
                          // Une connexion peut rattacher des commandes invitées
                          // (POST /auth/claim) : on recrée le bloc pour que
                          // l'historique reflète immédiatement le compte.
                          key: ValueKey('orders-home-${authBloc.state.status}'),
                          create: (_) =>
                              sl<OrdersBloc>()..add(const OrdersStarted()),
                          child: const HomeScreen(),
                        );
                      case 1:
                        return BlocProvider<SearchBloc>(
                          create: (_) =>
                              sl<SearchBloc>()
                                ..add(SearchStarted(zoneId: zoneId)),
                          child: const SearchScreen(),
                        );
                      case 2:
                        return BlocProvider<OrdersBloc>(
                          key: ValueKey('orders-tab-${authBloc.state.status}'),
                          create: (_) =>
                              sl<OrdersBloc>()..add(const OrdersStarted()),
                          child: const OrdersScreen(),
                        );
                      case 3:
                        return const FavoritesScreen();
                      default:
                        return BlocProvider<OrdersBloc>(
                          key: ValueKey('orders-account-${authBloc.state.status}'),
                          create: (_) =>
                              sl<OrdersBloc>()..add(const OrdersStarted()),
                          child: const AccountScreen(),
                        );
                    }
                  },
                  routes: detailRoutes(),
                ),
              ],
            ),
        ],
      ),
    ],
  );
}
