import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../core/data/catalog.dart';
import '../core/utils/ids.dart';
import '../features/catalog/presentation/bloc/catalog_bloc.dart';
import 'detail_pages.dart';
import 'navigation.dart';

/// Ouvre la fiche plat en takeover. Si l'utilisateur tape la carte restaurant
/// et qu'on ne vient pas déjà de la fiche resto, on ouvre le restaurant dans
/// le shell (comme le web : `/items/` takeover, `/restaurants/` shell).
Future<void> openItemPage(
  BuildContext context,
  String itemId, {
  String? restaurantId,
  bool fromRestaurant = false,
}) async {
  final router = GoRouter.maybeOf(context);
  // Le propriétaire est transmis par la carte (catalogue API) : sans lui,
  // `ItemBloc` devrait deviner le restaurant en parcourant le catalogue, ce
  // qui produisait « Restaurant introuvable. » pour les plats pourtant valides.
  final resolved = restaurantId != null && isApiObjectId(restaurantId)
      ? (itemId: itemId, restaurantId: restaurantId)
      : _resolveApiItem(context, itemId);
  final apiItemId = resolved?.itemId ?? itemId;
  final owner = resolved?.restaurantId ?? restaurantId;
  if (router != null) {
    final flag = fromRestaurant ? '1' : '0';
    final query = <String>[
      'fromRestaurant=$flag',
      if (owner != null && owner.isNotEmpty)
        'restaurantId=${Uri.encodeComponent(owner)}',
    ].join('&');
    final returnedRestaurantId = await router.push<String>(
      '/items/$apiItemId?$query',
    );
    if (!fromRestaurant && returnedRestaurantId != null && context.mounted) {
      router.push('/restaurants/$returnedRestaurantId');
    }
    return;
  }

  // Fallback pour les tests/widgets historiques montés sans go_router.
  final returnedRestaurantId = await pushTakeover<String>(
    context,
    itemPage(apiItemId, restaurantId: owner, fromRestaurant: fromRestaurant),
  );
  if (!fromRestaurant && returnedRestaurantId != null && context.mounted) {
    pushInShell(context, restaurantPage(returnedRestaurantId));
  }
}

/// Résout l'identité API d'un plat : les cartes du catalogue API portent déjà
/// l'ObjectId ; celles du catalogue de démonstration portent un id `item_*`
/// que l'API ne connaît pas. On retrouve alors le plat seedé par son nom.
({String itemId, String restaurantId})? _resolveApiItem(
  BuildContext context,
  String itemId,
) {
  try {
    final catalog = BlocProvider.of<CatalogBloc>(context, listen: false).state;
    for (final item in catalog.items) {
      if (item.id == itemId && item.restaurantId.isNotEmpty) {
        return (itemId: item.id, restaurantId: item.restaurantId);
      }
    }
    if (isApiObjectId(itemId)) return null;
    final legacy = Catalog.itemById(itemId);
    if (legacy == null) return null;
    final tokens = _nameTokens(legacy.name);
    for (final item in catalog.items) {
      final candidate = _nameTokens(item.name);
      if (candidate.isNotEmpty &&
          candidate.every((token) => tokens.contains(token)) &&
          item.restaurantId.isNotEmpty) {
        return (itemId: item.id, restaurantId: item.restaurantId);
      }
    }
  } on ProviderNotFoundException {
    return null;
  }
  return null;
}

List<String> _nameTokens(String name) => name
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
    .split(RegExp(r'\s+'))
    .where((token) => token.length > 2)
    .toList();
