import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/layout/kimchi_layout.dart';
import '../core/theme/app_theme.dart';
import '../features/onboarding/data/onboarding_storage.dart';
import '../features/onboarding/presentation/bloc/onboarding_cubit.dart';
import '../injection.dart';
import 'shell_cubit.dart';

/// Zone choisie lors de l'onboarding ; les écrans historiques qui n'ont pas
/// encore de BlocProvider lisent la même source via get_it.
String currentZoneId() => sl.isRegistered<OnboardingCubit>()
    ? sl<OnboardingCubit>().state.zoneId
    : OnboardingStorage.defaultZoneId;

/// Change d'onglet : go_router quand il est présent, ShellCubit en fallback
/// pour les tests/widgets historiques montés sans routeur.
void openTab(BuildContext context, int index) {
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    router.go(ShellCubit.pathOf(index));
    return;
  }
  // Les tests widget montés sans routeur peuvent fournir un ShellCubit via
  // get_it ; aucun Provider n'est nécessaire.
  if (sl.isRegistered<ShellCubit>()) sl<ShellCubit>().goToTab(index);
}

/// Pages takeover (fiche plat, checkout) : plein ecran, sans chrome du shell —
/// comme `client-shell.tsx` (`/cart/checkout` et `/items/`).
Future<T?> pushTakeover<T>(BuildContext context, Widget page) {
  return Navigator.of(context, rootNavigator: true).push<T>(
    MaterialPageRoute(
      builder: (_) => ColoredBox(
        color: KimchiColors.ivory,
        child: SafeArea(
          child: KimchiContentFrame(
            backgroundColor: KimchiColors.ivory,
            child: page,
          ),
        ),
      ),
    ),
  );
}

/// Pages qui restent dans le shell (restaurant, categorie, panier, detail
/// commande) — le header zone et le dock restent visibles.
void pushInShell(BuildContext context, Widget page) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
}
