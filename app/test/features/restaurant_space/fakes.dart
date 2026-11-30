import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/features/orders/domain/entities/order.dart';
import 'package:kimchi_client/features/restaurant_space/domain/entities/restaurant_menu.dart';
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
  contactName: 'Client Démo',
  contactPhone: '+22670123456',
  address: 'Portail rouge, Ouaga 2000',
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
    this.menuFailure,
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

  final List<MenuCategory> menuCategories = <MenuCategory>[
    const MenuCategory(id: 'cat_1', name: 'Plats'),
  ];
  final List<MenuItem> menuItems = <MenuItem>[
    const MenuItem(
      id: 'item_1',
      categoryId: 'cat_1',
      name: 'Riz gras',
      priceXof: 1500,
      available: true,
    ),
  ];

  Failure? menuFailure;
  int categoriesCalls = 0;
  int itemsCalls = 0;
  int createCategoryCalls = 0;
  int createItemCalls = 0;
  int updateItemCalls = 0;
  int deleteItemCalls = 0;
  String? lastMenuRestaurantId;

  @override
  Future<Result<List<MenuCategory>, Failure>> categories(
    String restaurantId,
  ) async {
    categoriesCalls++;
    lastMenuRestaurantId = restaurantId;
    final failure = menuFailure;
    if (failure != null) {
      return FailureResult<List<MenuCategory>, Failure>(failure);
    }
    return Success<List<MenuCategory>, Failure>(menuCategories);
  }

  @override
  Future<Result<List<MenuItem>, Failure>> items(String restaurantId) async {
    itemsCalls++;
    lastMenuRestaurantId = restaurantId;
    final failure = menuFailure;
    if (failure != null) return FailureResult<List<MenuItem>, Failure>(failure);
    return Success<List<MenuItem>, Failure>(menuItems);
  }

  @override
  Future<Result<MenuCategory, Failure>> createCategory(
    String restaurantId,
    String name,
  ) async {
    createCategoryCalls++;
    lastMenuRestaurantId = restaurantId;
    final category = MenuCategory(id: 'cat_new', name: name);
    menuCategories.add(category);
    return Success<MenuCategory, Failure>(category);
  }

  @override
  Future<Result<MenuItem, Failure>> createItem(
    String restaurantId,
    MenuItemInput input,
  ) async {
    createItemCalls++;
    lastMenuRestaurantId = restaurantId;
    final item = MenuItem(
      id: 'item_new',
      categoryId: input.categoryId,
      name: input.name,
      priceXof: input.priceXof,
      description: input.description,
      photo: input.photo,
      available: input.available,
    );
    menuItems.add(item);
    return Success<MenuItem, Failure>(item);
  }

  @override
  Future<Result<MenuItem, Failure>> updateItem(
    String restaurantId,
    String itemId,
    Map<String, dynamic> body,
  ) async {
    updateItemCalls++;
    lastMenuRestaurantId = restaurantId;
    final index = menuItems.indexWhere((item) => item.id == itemId);
    if (index < 0) {
      return FailureResult<MenuItem, Failure>(
        const ServerFailure('introuvable', statusCode: 404),
      );
    }
    final previous = menuItems[index];
    final updated = previous.copyWith(
      name: body['name']?.toString(),
      priceXof: body['priceXof'] is num
          ? (body['priceXof'] as num).toInt()
          : null,
      available: body['available'] is bool ? body['available'] as bool : null,
    );
    menuItems[index] = updated;
    return Success<MenuItem, Failure>(updated);
  }

  @override
  Future<Result<void, Failure>> deleteItem(
    String restaurantId,
    String itemId,
  ) async {
    deleteItemCalls++;
    lastMenuRestaurantId = restaurantId;
    menuItems.removeWhere((item) => item.id == itemId);
    return const Success<void, Failure>(null);
  }
}
