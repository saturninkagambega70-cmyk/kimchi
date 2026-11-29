import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/features/orders/domain/entities/order.dart';
import 'package:kimchi_client/features/restaurant_space/domain/entities/restaurant_operation.dart';
import 'package:kimchi_client/features/restaurant_space/domain/repositories/restaurant_space_repository.dart';

final testRestaurantOrder = Order(
  id: 'order_1',
  orderNumber: 'KH-20261129-0001-123',
  restaurantId: 'rest_1',
  restaurantName: 'Chez Awa',
  items: const [
    OrderItem(
      menuItemId: 'item_1',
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
);

final testRestaurantOperation = RestaurantOperation(
  id: 'rest_1',
  name: 'Chez Awa',
  acceptingOrders: true,
  minOrderXof: 1000,
);

/// Repository en mémoire : mêmes signatures que le contrat, sans Dio.
class StubRestaurantSpaceRepository implements RestaurantSpaceRepository {
  StubRestaurantSpaceRepository({
    OrderPage? page,
    this.ordersFailure,
    this.transitionFailure,
    this.operationFailure,
    this.acceptingFailure,
    this.minFailure,
    Order? transitioned,
    RestaurantOperation? stubOperation,
    RestaurantOperation? patched,
  }) : page =
           page ??
           OrderPage(
             items: [testRestaurantOrder],
             page: 1,
             limit: 20,
             total: 1,
           ),
       transitioned = transitioned ?? testRestaurantOrder,
       stubOperation = stubOperation ?? testRestaurantOperation,
       patched = patched ?? testRestaurantOperation;

  final OrderPage page;
  final Order transitioned;
  final RestaurantOperation stubOperation;
  final RestaurantOperation patched;

  Failure? ordersFailure;
  Failure? transitionFailure;
  Failure? operationFailure;
  Failure? acceptingFailure;
  Failure? minFailure;

  int ordersCalls = 0;
  int transitionCalls = 0;
  int operationCalls = 0;
  int acceptingCalls = 0;
  int minCalls = 0;
  String? lastOrdersRestaurantId;
  String? lastTransitionOrderId;
  OrderStatus? lastTransitionStatus;
  String? lastPatchedRestaurantId;
  Map<String, dynamic>? lastPatch;

  @override
  Future<Result<OrderPage, Failure>> orders({
    String? restaurantId,
    int page = 1,
    int limit = 20,
  }) async {
    ordersCalls++;
    lastOrdersRestaurantId = restaurantId;
    final failure = ordersFailure;
    if (failure != null) return FailureResult<OrderPage, Failure>(failure);
    return Success<OrderPage, Failure>(this.page);
  }

  @override
  Future<Result<Order, Failure>> transitionStatus(
    String orderId,
    OrderStatus status,
  ) async {
    transitionCalls++;
    lastTransitionOrderId = orderId;
    lastTransitionStatus = status;
    final failure = transitionFailure;
    if (failure != null) return FailureResult<Order, Failure>(failure);
    return Success<Order, Failure>(transitioned.copyWithStatus(status));
  }

  @override
  Future<Result<RestaurantOperation, Failure>> operation(
    String restaurantId,
  ) async {
    operationCalls++;
    final failure = operationFailure;
    if (failure != null) {
      return FailureResult<RestaurantOperation, Failure>(failure);
    }
    return Success<RestaurantOperation, Failure>(stubOperation);
  }

  @override
  Future<Result<RestaurantOperation, Failure>> setAcceptingOrders(
    String restaurantId,
    bool value,
  ) async {
    acceptingCalls++;
    lastPatchedRestaurantId = restaurantId;
    lastPatch = {'acceptingOrders': value};
    final failure = acceptingFailure;
    if (failure != null) {
      return FailureResult<RestaurantOperation, Failure>(failure);
    }
    return Success<RestaurantOperation, Failure>(
      patched.copyWith(acceptingOrders: value),
    );
  }

  @override
  Future<Result<RestaurantOperation, Failure>> setMinOrderXof(
    String restaurantId,
    int valueXof,
  ) async {
    minCalls++;
    lastPatchedRestaurantId = restaurantId;
    lastPatch = {'minOrderXof': valueXof};
    final failure = minFailure;
    if (failure != null) {
      return FailureResult<RestaurantOperation, Failure>(failure);
    }
    return Success<RestaurantOperation, Failure>(
      patched.copyWith(minOrderXof: valueXof),
    );
  }
}
