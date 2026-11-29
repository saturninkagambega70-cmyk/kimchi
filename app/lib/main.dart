import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';

import 'app/router.dart';
import 'app/shell_cubit.dart';
import 'core/i18n/i18n.dart';
import 'core/i18n/locale_cubit.dart';
import 'core/layout/kimchi_layout.dart';
import 'core/theme/app_theme.dart';
import 'features/account/presentation/bloc/account_bloc.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/auth/presentation/bloc/auth_event.dart';
import 'features/auth/presentation/widgets/phone_verification_observer.dart';
import 'features/account/presentation/bloc/account_event.dart';
import 'features/cart/presentation/bloc/cart_cubit.dart';
import 'features/catalog/presentation/bloc/catalog_bloc.dart';
import 'features/catalog/presentation/bloc/catalog_event.dart';
import 'features/checkout/presentation/bloc/delivery_cubit.dart';
import 'features/favorites/presentation/bloc/favorites_bloc.dart';
import 'features/onboarding/presentation/bloc/onboarding_cubit.dart';
import 'features/orders/presentation/bloc/checkout_bloc.dart';
import 'features/restaurant/presentation/bloc/review_cubit.dart';
import 'injection.dart';

/// Kimchi — interface client mobile. Le rendu reste celui du prototype ;
/// cette couche ne fait que brancher get_it, les blocs partagés et go_router.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    ),
  );
  await I18n.load();
  await configureDependencies();
  final localeCubit = sl<LocaleCubit>();
  await localeCubit.load();
  final authBloc = sl<AuthBloc>();
  final cartCubit = sl<CartCubit>();
  final onboarding = sl<OnboardingCubit>();
  final account = sl<AccountBloc>();
  final favorites = sl<FavoritesBloc>();
  await cartCubit.load();
  await onboarding.load();
  // Restoration en tâche de fond : le routeur ne bloque pas le démarrage.
  authBloc.stream.listen((state) {
    // Le profil et les favoris changent de backend selon la session : on
    // recharge quand la restauration / la connexion / le logout aboutit.
    if (state.isAuthenticated || state.isGuest) {
      account.add(AccountStarted(user: state.user));
      favorites.add(const FavoritesRefreshed());
    }
  });
  authBloc.add(const AuthStarted());
  account.add(AccountStarted(user: authBloc.state.user));
  favorites.add(const FavoritesStarted());
  runApp(
    KimchiApp(
      authBloc: authBloc,
      cartCubit: cartCubit,
      localeCubit: localeCubit,
      router: createAppRouter(authBloc: authBloc),
    ),
  );
}

class KimchiApp extends StatelessWidget {
  const KimchiApp({
    super.key,
    required this.authBloc,
    required this.cartCubit,
    required this.localeCubit,
    required this.router,
  });

  final AuthBloc authBloc;
  final CartCubit cartCubit;
  final LocaleCubit localeCubit;
  final GoRouter router;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: authBloc),
        BlocProvider.value(value: cartCubit),
        BlocProvider.value(value: localeCubit),
        BlocProvider.value(value: sl<ShellCubit>()),
        BlocProvider.value(value: sl<OnboardingCubit>()),
        BlocProvider.value(value: sl<DeliveryCubit>()),
        BlocProvider.value(value: sl<FavoritesBloc>()),
        BlocProvider.value(value: sl<AccountBloc>()),
        BlocProvider.value(value: sl<ReviewCubit>()),
        // CatalogBloc vit au-dessus du routeur : il est partagé par les cinq
        // onglets et par les routes takeover (InfoStep), sans être recréé à
        // chaque changement d'onglet. La zone est lue une seule fois ici.
        BlocProvider<CatalogBloc>(
          create: (_) => sl<CatalogBloc>()
            ..add(CatalogStarted(zoneId: sl<OnboardingCubit>().state.zoneId)),
        ),
        BlocProvider<CheckoutBloc>(create: (_) => sl<CheckoutBloc>()),
      ],
      child: BlocBuilder<LocaleCubit, Locale>(
        builder: (context, locale) {
          return PhoneVerificationObserver(
            child: MaterialApp.router(
              title: 'Kimchi',
              debugShowCheckedModeBanner: false,
              theme: KimchiTheme.light(),
              locale: locale,
              supportedLocales: I18n.supportedLocales,
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              scrollBehavior: const KimchiScrollBehavior(),
              routerConfig: router,
              builder: (context, child) {
                final mq = MediaQuery.of(context);
                final scale = mq.textScaler.clamp(
                  minScaleFactor: 0.85,
                  maxScaleFactor: 1.35,
                );
                return MediaQuery(
                  data: mq.copyWith(textScaler: scale),
                  child: child ?? const SizedBox.shrink(),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
