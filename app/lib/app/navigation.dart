import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/layout/kimchi_layout.dart';
import '../core/state/app_state.dart';
import '../core/theme/app_theme.dart';

const _tabPaths = ['/home', '/search', '/orders', '/favorites', '/account'];

/// Change d'onglet : go_router quand il est présent, AppState en fallback
/// pour les tests/widgets historiques montés sans routeur.
void openTab(BuildContext context, int index) {
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    router.go(_tabPaths[index.clamp(0, _tabPaths.length - 1)]);
    return;
  }
  context.read<AppState>().goToTab(index);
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
