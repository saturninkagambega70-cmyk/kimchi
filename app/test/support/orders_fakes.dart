import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/features/orders/domain/entities/order.dart';
import 'package:kimchi_client/features/orders/domain/repositories/orders_repository.dart';

import 'api_json_fakes.dart' as api;

final testPlacedOrder = Order(
  id: 'order_1',
  orderNumber: 'KH-20261129-0001-123',
  restaurantId: api.apiRestaurantId,
  restaurantName: 'Chez Awa',
  items: const [
    OrderItem(
      menuItemId: api.apiMenuItemId,
      name: 'Riz gras',
      qty: 2,
      unitPriceXof: 2500,
    ),
  ],
  status: OrderStatus.placed,
  fulfillmentMode: FulfillmentMode.delivery,
  paymentMethod: PaymentMethod.mobileMoney,
  subtotalXof: 5000,
  deliveryFeeXof: 500,
  totalXof: 5500,
  placedAt: DateTime(2026, 11, 29, 12),
  statusHistory: [
    OrderCheckpoint(status: OrderStatus.placed, at: DateTime(2026, 11, 29, 12)),
  ],
  address: 'Portail rouge',
);

final testDeliveredOrder = Order(
  id: 'order_2',
  orderNumber: 'KH-20261128-0002-456',
  restaurantId: api.apiRestaurantId,
  restaurantName: 'Chez Awa',
  items: const [
    OrderItem(
      menuItemId: api.apiMenuItemId,
      name: 'Riz gras',
      qty: 1,
      unitPriceXof: 2500,
    ),
  ],
  status: OrderStatus.delivered,
  fulfillmentMode: FulfillmentMode.pickup,
  paymentMethod: PaymentMethod.cash,
  subtotalXof: 2500,
  deliveryFeeXof: 0,
  totalXof: 2500,
  placedAt: DateTime(2026, 11, 28, 12),
  statusHistory: [
    OrderCheckpoint(status: OrderStatus.placed, at: DateTime(2026, 11, 28, 12)),
    OrderCheckpoint(
      status: OrderStatus.delivered,
      at: DateTime(2026, 11, 28, 13),
    ),
  ],
);

/// Repository en mémoire : mêmes signatures que l'API, sans Dio.
class StubOrdersRepository implements OrdersRepository {
  StubOrdersRepository({
    this.createFailure,
    this.listFailure,
    this.detailFailure,
    this.cancelFailure,
    this.rateFailure,
    Order? detail,
    Order? cancelled,
    Order? rated,
  }) : detailOrder = detail ?? testPlacedOrder,
       cancelledOrder =
           cancelled ?? testPlacedOrder.copyWithStatus(OrderStatus.cancelled),
       ratedOrder = rated ?? testDeliveredOrder.withRating;

  Failure? createFailure;
  Failure? listFailure;
  Failure? detailFailure;
  Failure? cancelFailure;
  Failure? rateFailure;
  Order detailOrder;
  Order cancelledOrder;
  Order ratedOrder;
  int createCalls = 0;
  int listCalls = 0;
  int detailCalls = 0;
  int cancelCalls = 0;
  int rateCalls = 0;
  int guestCreateCalls = 0;
  int guestDetailCalls = 0;
  int guestCancelCalls = 0;
  int claimCalls = 0;
  List<String> lastClaimedTokens = const <String>[];
  CreateOrderInput? lastInput;

  @override
  Future<Result<Order, Failure>> createOrder(CreateOrderInput input) async {
    createCalls++;
    lastInput = input;
    final failure = createFailure;
    if (failure != null) return FailureResult<Order, Failure>(failure);
    final item = input.items.firstOrNull;
    return Success<Order, Failure>(
      testPlacedOrder.copyWith(
        restaurantId: input.restaurantId,
        items: [
          OrderItem(
            menuItemId: item?.menuItemId ?? api.apiMenuItemId,
            name: 'Riz gras',
            qty: item?.qty ?? 1,
            unitPriceXof: 2500,
          ),
        ],
        fulfillmentMode: input.fulfillmentMode,
        paymentMethod: input.paymentMethod,
        address: input.address,
      ),
    );
  }

  @override
  Future<Result<OrderPage, Failure>> listOrders({
    int page = 1,
    int limit = 20,
  }) async {
    listCalls++;
    final failure = listFailure;
    if (failure != null) return FailureResult<OrderPage, Failure>(failure);
    return Success<OrderPage, Failure>(
      OrderPage(
        items: [testPlacedOrder, testDeliveredOrder],
        page: page,
        limit: limit,
        total: 2,
      ),
    );
  }

  @override
  Future<Result<Order, Failure>> orderDetail(String orderId) async {
    detailCalls++;
    final failure = detailFailure;
    if (failure != null) return FailureResult<Order, Failure>(failure);
    return Success<Order, Failure>(detailOrder);
  }

  @override
  Future<Result<Order, Failure>> cancelOrder(
    String orderId, {
    String? reason,
  }) async {
    cancelCalls++;
    final failure = cancelFailure;
    if (failure != null) return FailureResult<Order, Failure>(failure);
    return Success<Order, Failure>(cancelledOrder);
  }

  @override
  Future<Result<Order, Failure>> rateOrder(
    String orderId, {
    required int score,
    String? comment,
  }) async {
    rateCalls++;
    final failure = rateFailure;
    if (failure != null) return FailureResult<Order, Failure>(failure);
    return Success<Order, Failure>(ratedOrder);
  }

  @override
  Future<Result<GuestCheckoutResult, Failure>> createGuestOrder(
    CreateOrderInput input,
  ) async {
    guestCreateCalls++;
    lastInput = input;
    final failure = createFailure;
    if (failure != null) {
      return FailureResult<GuestCheckoutResult, Failure>(failure);
    }
    final order = await createOrder(input);
    return order.when(
      success: (value) => Success<GuestCheckoutResult, Failure>(
        GuestCheckoutResult(
          order: value,
          accessToken: 'guest-token-${value.id}',
        ),
      ),
      failure: (error) =>
          FailureResult<GuestCheckoutResult, Failure>(error),
    );
  }

  @override
  Future<Result<Order, Failure>> guestOrderDetail(
    String orderId,
    String accessToken,
  ) async {
    guestDetailCalls++;
    final failure = detailFailure;
    if (failure != null) return FailureResult<Order, Failure>(failure);
    return Success<Order, Failure>(detailOrder);
  }

  @override
  Future<Result<Order, Failure>> guestCancelOrder(
    String orderId,
    String accessToken, {
    String? reason,
  }) async {
    guestCancelCalls++;
    final failure = cancelFailure;
    if (failure != null) return FailureResult<Order, Failure>(failure);
    return Success<Order, Failure>(cancelledOrder);
  }

  @override
  Future<Result<int, Failure>> claimGuestOrders(List<String> tokens) async {
    claimCalls++;
    lastClaimedTokens = tokens;
    return Success<int, Failure>(tokens.length);
  }
}

extension _OrderCopy on Order {
  Order copyWith({
    String? restaurantId,
    List<OrderItem>? items,
    FulfillmentMode? fulfillmentMode,
    PaymentMethod? paymentMethod,
    String? address,
  }) => Order(
    id: id,
    orderNumber: orderNumber,
    restaurantId: restaurantId ?? this.restaurantId,
    restaurantName: restaurantName,
    items: items ?? this.items,
    status: status,
    fulfillmentMode: fulfillmentMode ?? this.fulfillmentMode,
    paymentMethod: paymentMethod ?? this.paymentMethod,
    subtotalXof: subtotalXof,
    deliveryFeeXof: deliveryFeeXof,
    totalXof: totalXof,
    placedAt: placedAt,
    statusHistory: statusHistory,
    address: address ?? this.address,
  );

  Order get withRating => Order(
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
    statusHistory: statusHistory,
    address: address,
    rating: OrderRating(score: 5, at: DateTime(2026, 11, 29, 13)),
  );
}
