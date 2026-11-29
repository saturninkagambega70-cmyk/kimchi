import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'app/router.dart';
import 'core/i18n/i18n.dart';
import 'core/layout/kimchi_layout.dart';
import 'core/state/app_state.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/auth/presentation/bloc/auth_event.dart';
import 'features/cart/data/app_state_cart_bridge.dart';
import 'features/cart/presentation/bloc/cart_cubit.dart';
import 'features/orders/presentation/bloc/checkout_bloc.dart';
import 'injection.dart';

/// Kimchi — interface client mobile. Le rendu reste celui du prototype ;
/// cette couche ne fait que brancher get_it, l'AuthBloc unique et go_router.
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
  final state = await AppState.create();
  final authBloc = sl<AuthBloc>();
  final cartCubit = sl<CartCubit>();
  await cartCubit.load();
  // Les écrans non migrés lisent le même panier via AppState (projection).
  AppStateCartBridge(cartCubit, state);
  // Restoration en tâche de fond : le routeur ne bloque pas le démarrage.
  authBloc.add(const AuthStarted());
  runApp(
    KimchiApp(
      state: state,
      authBloc: authBloc,
      cartCubit: cartCubit,
      router: createAppRouter(authBloc: authBloc, appState: state),
    ),
  );
}

class KimchiApp extends StatelessWidget {
  const KimchiApp({
    super.key,
    required this.state,
    required this.authBloc,
    required this.cartCubit,
    required this.router,
  });

  final AppState state;
  final AuthBloc authBloc;
  final CartCubit cartCubit;
  final GoRouter router;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: state,
      child: BlocProvider.value(
        value: authBloc,
        child: BlocProvider.value(
          value: cartCubit,
          child: BlocProvider<CheckoutBloc>(
            create: (_) => sl<CheckoutBloc>(),
            child: MaterialApp.router(
              title: 'Kimchi',
              debugShowCheckedModeBanner: false,
              theme: KimchiTheme.light(),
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
          ),
        ),
      ),
    );
  }
}
