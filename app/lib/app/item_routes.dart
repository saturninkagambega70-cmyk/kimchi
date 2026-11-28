import 'package:flutter/material.dart';

import '../features/item/item_screen.dart';
import '../features/restaurant/restaurant_screen.dart';
import 'navigation.dart';

/// Ouvre la fiche plat en takeover. Si l'utilisateur tape la carte restaurant
/// et qu'on ne vient pas deja de la fiche resto, on pousse le restaurant
/// dans le shell (comme le web : `/items/` takeover, `/restaurants/` shell).
Future<void> openItemPage(
  BuildContext context,
  String itemId, {
  bool fromRestaurant = false,
}) async {
  final restaurantId = await pushTakeover<String>(
    context,
    ItemScreen(itemId: itemId, fromRestaurant: fromRestaurant),
  );
  if (!fromRestaurant && restaurantId != null && context.mounted) {
    pushInShell(context, RestaurantScreen(restaurantId: restaurantId));
  }
}
