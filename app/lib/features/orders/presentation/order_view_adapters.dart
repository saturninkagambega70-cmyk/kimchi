import '../../../core/models/models.dart' as legacy;
import '../domain/entities/order.dart';

/// Adaptateurs présentation → vues historiques (`order_views.dart`).
///
/// Les widgets de suivi existants sont gelés (thème/i18n inchangés) : on leur
/// fournit les mêmes modèles, construits à partir des entités de l'API. Aucune
/// valeur n'est inventée : les checkpoints sont ceux renvoyés par le serveur.
extension ApiOrderStatusView on OrderStatus {
  legacy.OrderStatus get legacyStatus => switch (this) {
    OrderStatus.placed => legacy.OrderStatus.placed,
    OrderStatus.accepted => legacy.OrderStatus.accepted,
    OrderStatus.preparing => legacy.OrderStatus.preparing,
    OrderStatus.ready => legacy.OrderStatus.ready,
    OrderStatus.pickedUp => legacy.OrderStatus.onTheWay,
    OrderStatus.delivered => legacy.OrderStatus.delivered,
    OrderStatus.cancelled => legacy.OrderStatus.declined,
  };
}

extension ApiOrderView on Order {
  legacy.OrderModel toLegacyModel() => legacy.OrderModel(
    id: id,
    restaurantId: restaurantId,
    restaurantName: restaurantName,
    lines: [
      for (final item in items)
        legacy.CartLine(
          itemId: item.menuItemId,
          restaurantId: restaurantId,
          name: item.name,
          priceXof: item.unitPriceXof,
          quantity: item.qty,
          photoAsset: null,
          note: item.note,
        ),
    ],
    paymentMode: fulfillmentMode == FulfillmentMode.pickup
        ? legacy.PaymentMode.pickup
        : switch (paymentMethod) {
            PaymentMethod.cash => legacy.PaymentMode.codFull,
            PaymentMethod.mobileMoney => legacy.PaymentMode.prepaidOrange,
          },
    deliveryFeeXof: deliveryFeeXof,
    placedAt: placedAt,
    checkpoints: [
      for (final checkpoint in statusHistory)
        legacy.OrderCheckpoint(
          status: checkpoint.status.legacyStatus,
          at: checkpoint.at,
        ),
    ],
    addressHint: address,
  );
}
