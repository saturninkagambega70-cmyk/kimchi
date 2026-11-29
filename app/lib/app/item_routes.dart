import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/item/item_screen.dart';
import '../features/restaurant/restaurant_screen.dart';
import 'navigation.dart';

/// Ouvre la fiche plat en takeover. Si l'utilisateur tape la carte restaurant
/// et qu'on ne vient pas déjà de la fiche resto, on ouvre le restaurant dans
/// le shell (comme le web : `/items/` takeover, `/restaurants/` shell).
Future<void> openItemPage(
  BuildContext context,
  String itemId, {
  bool fromRestaurant = false,
}) async {
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    final flag = fromRestaurant ? '1' : '0';
    final restaurantId = await router.push<String>(
      '/items/$itemId?fromRestaurant=$flag',
    );
    if (!fromRestaurant && restaurantId != null && context.mounted) {
      router.push('/restaurants/$restaurantId');
    }
    return;
  }

  // Fallback pour les tests/widgets historiques montés sans go_router.
  final restaurantId = await pushTakeover<String>(
    context,
    ItemScreen(itemId: itemId, fromRestaurant: fromRestaurant),
  );
  if (!fromRestaurant && restaurantId != null && context.mounted) {
    pushInShell(context, RestaurantScreen(restaurantId: restaurantId));
  }
}
