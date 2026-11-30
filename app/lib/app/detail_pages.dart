import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../features/item/presentation/screens/item_screen.dart';
import '../features/orders/presentation/screens/order_detail_screen.dart';
import '../features/orders/presentation/bloc/order_detail_bloc.dart';
import '../features/restaurant/presentation/bloc/item_bloc.dart';
import '../features/restaurant/presentation/bloc/restaurant_bloc.dart';
import '../features/restaurant/presentation/screens/restaurant_screen.dart';
import '../injection.dart';

/// Fabriques des écrans de détail : un seul endroit où le bloc de feature est
/// créé (depuis le composition root) et où l'événement d'ouverture est envoyé.
///
/// Le routeur, les cartes du catalogue, les favoris, le panier, le compte et
/// les pushes locaux passent tous par ici : un écran de détail ne peut plus
/// être monté sans son `BlocProvider` (ProviderNotFoundException).
Widget restaurantPage(String restaurantId) => BlocProvider<RestaurantBloc>(
  create: (_) => sl<RestaurantBloc>()..add(RestaurantOpened(restaurantId)),
  child: RestaurantScreen(restaurantId: restaurantId),
);

/// Fiche plat — l'`itemId` vient de la navigation, le `restaurantId` est
/// optionnel (fourni par la fiche restaurant quand on vient de celle-ci).
Widget itemPage(
  String itemId, {
  String? restaurantId,
  bool fromRestaurant = false,
}) => BlocProvider<ItemBloc>(
  create: (_) =>
      sl<ItemBloc>()..add(ItemOpened(itemId, restaurantId: restaurantId)),
  child: ItemScreen(
    itemId: itemId,
    restaurantId: restaurantId,
    fromRestaurant: fromRestaurant,
  ),
);

Widget orderDetailPage(String orderId, {String? guestToken}) =>
    BlocProvider<OrderDetailBloc>(
      create: (_) => sl<OrderDetailBloc>()
        ..add(OrderDetailOpened(orderId, guestToken: guestToken)),
      child: OrderDetailScreen(orderId: orderId),
    );
