import '../../../core/models/models.dart' hide CartLine;
import '../domain/entities/cart_line.dart';

export '../data/cart_storage.dart';
export '../domain/entities/cart_line.dart';
export '../domain/repositories/cart_storage.dart';
export 'bloc/cart_cubit.dart';

/// Pont explicite entre le plat du catalogue historique et la ligne du panier.
/// Les prix envoyés à l'API sont toujours recalculés côté serveur.
CartLine cartLineFromMenuItem(
  MenuItemModel item, {
  int quantity = 1,
  String? note,
}) {
  return CartLine.fromItemSnapshot(
    itemId: item.id,
    restaurantId: item.restaurantId,
    name: item.name,
    priceXof: item.priceXof,
    photo: item.photoAsset,
    quantity: quantity,
    note: note,
  );
}
