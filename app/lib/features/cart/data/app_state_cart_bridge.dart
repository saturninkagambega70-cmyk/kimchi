import 'dart:async';

import '../../../core/models/models.dart';
import '../../../core/state/app_state.dart';
import '../presentation/bloc/cart_cubit.dart';

/// Pont de migration : le panier vit dans `CartCubit`, mais les écrans encore
/// branchés sur `AppState` (gate livraison, tunnel de confirmation, checkout)
/// continuent à voir les mêmes lignes. Aucune logique métier ici : uniquement
/// une projection d'état, à retirer quand ces écrans seront migrés à leur tour.
class AppStateCartBridge {
  AppStateCartBridge(this._cart, this._state) {
    _subscription = _cart.stream.listen(_mirror);
    _mirror(_cart.state);
  }

  final CartCubit _cart;
  final AppState _state;
  late final StreamSubscription<CartState> _subscription;

  void _mirror(CartState cart) {
    _state.syncCartLines([
      for (final line in cart.lines)
        CartLine(
          itemId: line.itemId,
          restaurantId: line.restaurantId,
          name: line.name,
          priceXof: line.priceXof,
          quantity: line.quantity,
          photoAsset: line.photo,
          note: line.note,
        ),
    ]);
  }

  void dispose() => _subscription.cancel();
}
