import 'package:equatable/equatable.dart';

/// Entités de commande — Dart pur : ni Flutter, ni Dio, ni JSON.
/// Tous les montants sont des entiers XOF ; les prix affichés viennent de
/// l'API (recalcul serveur), jamais du panier client.

enum OrderStatus {
  placed,
  accepted,
  preparing,
  ready,
  pickedUp,
  delivered,
  cancelled,
}

extension OrderStatusI18n on OrderStatus {
  /// Libellés FR : `cancelled` = annulation par le client, `rejected`/`refused`
  /// = refus du restaurant. Ce sont deux réalités distinctes (FR-08).
  String get labelKey => switch (this) {
    OrderStatus.placed => 'client.orders.status.held',
    OrderStatus.accepted => 'client.orders.status.accepted',
    OrderStatus.preparing => 'client.orders.status.preparing',
    OrderStatus.ready => 'client.orders.status.ready',
    OrderStatus.pickedUp => 'client.orders.status.en_route',
    OrderStatus.delivered => 'client.orders.status.delivered',
    OrderStatus.cancelled => 'client.orders.status.cancelled',
  };

  /// Aucun fonds ne reste « détenu/sécurisé » une fois la commande annulée.
  /// Le refus restaurant n'est pas une valeur wire de l'API : il arrive sous
  /// `declined` côté modèle legacy, et est filtré dans ce modèle-là.
  bool get fundsHeld => this != OrderStatus.cancelled;

  bool get isTerminal =>
      this == OrderStatus.delivered || this == OrderStatus.cancelled;
}

enum FulfillmentMode { delivery, pickup }

enum PaymentMethod { cash, mobileMoney }

extension PaymentMethodI18n on PaymentMethod {
  String get labelKey => switch (this) {
    PaymentMethod.cash => 'client.checkout.cod',
    PaymentMethod.mobileMoney => 'client.checkout.payChoose',
  };
}

/// Ligne de commande such that l'UI affiche les mêmes libellés qu'avant.
class OrderItem extends Equatable {
  const OrderItem({
    required this.menuItemId,
    required this.name,
    required this.qty,
    required this.unitPriceXof,
    this.note,
  });

  final String menuItemId;
  final String name;
  final int qty;
  final int unitPriceXof;
  final String? note;

  int get totalXof => unitPriceXof * qty;

  @override
  List<Object?> get props => [menuItemId, name, qty, unitPriceXof, note];
}

class OrderCheckpoint extends Equatable {
  const OrderCheckpoint({required this.status, required this.at, this.by});

  final OrderStatus status;
  final DateTime at;
  final String? by;

  @override
  List<Object?> get props => [status, at, by];
}

class OrderRating extends Equatable {
  const OrderRating({required this.score, this.comment, this.at});

  final int score;
  final String? comment;
  final DateTime? at;

  @override
  List<Object?> get props => [score, comment, at];
}

/// Commande serveur — état réel uniquement (jamais de statut simulé côté app).
class Order extends Equatable {
  const Order({
    required this.id,
    required this.orderNumber,
    required this.restaurantId,
    required this.restaurantName,
    required this.items,
    required this.status,
    required this.fulfillmentMode,
    required this.paymentMethod,
    required this.subtotalXof,
    required this.deliveryFeeXof,
    required this.totalXof,
    required this.placedAt,
    required this.statusHistory,
    this.address,
    this.contactName,
    this.contactPhone,
    this.cancelReason,
    this.rating,
  });

  final String id;
  final String orderNumber;
  final String restaurantId;
  final String restaurantName;
  final List<OrderItem> items;
  final OrderStatus status;
  final FulfillmentMode fulfillmentMode;
  final PaymentMethod paymentMethod;
  final int subtotalXof;
  final int deliveryFeeXof;
  final int totalXof;
  final DateTime placedAt;
  final List<OrderCheckpoint> statusHistory;
  final String? address;
  final String? contactName;
  final String? contactPhone;
  final String? cancelReason;
  final OrderRating? rating;

  DateTime? checkpointAt(OrderStatus status) {
    for (final checkpoint in statusHistory) {
      if (checkpoint.status == status) return checkpoint.at;
    }
    return null;
  }

  /// Client : annulation seulement tant que la commande est `placed`.
  bool get canCancel => status == OrderStatus.placed;

  /// Note possible seulement pour une commande livrée non encore notée.
  bool get canRate => status == OrderStatus.delivered && rating == null;

  /// Copie avec un nouveau checkpoint — utilisée par les tests et les mises
  /// à jour optimistes après annulation/rating.
  Order copyWithStatus(OrderStatus status, {DateTime? at}) => Order(
    id: id,
    orderNumber: orderNumber,
    restaurantId: restaurantId,
    restaurantName: restaurantName,
    items: items,
    status: status,
    fulfillmentMode: fulfillmentMode,
    paymentMethod: paymentMethod,
    subtotalXof: subtotalXof,
    deliveryFeeXof: deliveryFeeXof,
    totalXof: totalXof,
    placedAt: placedAt,
    statusHistory: [
      ...statusHistory,
      OrderCheckpoint(status: status, at: at ?? DateTime.now()),
    ],
    address: address,
    contactName: contactName,
    contactPhone: contactPhone,
    cancelReason: cancelReason,
    rating: rating,
  );

  @override
  List<Object?> get props => [
    id,
    orderNumber,
    restaurantId,
    restaurantName,
    items,
    status,
    fulfillmentMode,
    paymentMethod,
    subtotalXof,
    deliveryFeeXof,
    totalXof,
    placedAt,
    statusHistory,
    address,
    contactName,
    contactPhone,
    cancelReason,
    rating,
  ];
}

/// Résultat d'une commande passée sans compte. Le jeton est un secret à usage
/// unique par commande : il autorise le suivi/annulation et le rattachement
/// (`POST /auth/claim`) lors de la création d'un compte. Le serveur ne renvoie
/// jamais ce jeton ailleurs que dans cette réponse de création.
class GuestCheckoutResult extends Equatable {
  const GuestCheckoutResult({
    required this.order,
    required this.accessToken,
  });

  final Order order;
  final String accessToken;

  @override
  List<Object?> get props => [order, accessToken];
}

class OrderPage extends Equatable {
  const OrderPage({
    required this.items,
    required this.page,
    required this.limit,
    required this.total,
  });

  final List<Order> items;
  final int page;
  final int limit;
  final int total;

  bool get hasMore => page * limit < total;

  @override
  List<Object?> get props => [items, page, limit, total];
}

/// Requête de création — les prix ne sont jamais envoyés au serveur.
class CreateOrderInput extends Equatable {
  const CreateOrderInput({
    required this.restaurantId,
    required this.items,
    required this.fulfillmentMode,
    required this.paymentMethod,
    this.address,
    this.contactName,
    this.contactPhone,
  });

  final String restaurantId;
  final List<CreateOrderItem> items;
  final FulfillmentMode fulfillmentMode;
  final PaymentMethod paymentMethod;
  final String? address;
  final String? contactName;
  final String? contactPhone;

  @override
  List<Object?> get props => [
    restaurantId,
    items,
    fulfillmentMode,
    paymentMethod,
    address,
    contactName,
    contactPhone,
  ];
}

class CreateOrderItem extends Equatable {
  const CreateOrderItem({
    required this.menuItemId,
    required this.qty,
    this.note,
  });

  final String menuItemId;
  final int qty;
  final String? note;

  @override
  List<Object?> get props => [menuItemId, qty, note];
}
