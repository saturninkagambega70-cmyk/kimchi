import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/features/admin/domain/entities/admin_overview.dart';
import 'package:kimchi_client/features/admin/domain/repositories/admin_repository.dart';
import 'package:kimchi_client/features/restaurant_space/domain/entities/restaurant_operation.dart';

final testAdminOverview = AdminOverview(
  restaurants: 2,
  menuItems: 14,
  users: 8,
  ordersByStatus: const {'placed': 3, 'delivered': 5},
  deliveredRevenueXof: 125000,
);

final testPatchedOperation = RestaurantOperation(
  id: 'rest_1',
  name: 'Chez Awa',
  acceptingOrders: false,
  minOrderXof: 2500,
);

class StubAdminRepository implements AdminRepository {
  StubAdminRepository({
    AdminOverview? stubOverview,
    RestaurantOperation? patched,
    this.overviewFailure,
    this.patchFailure,
  }) : stubOverview = stubOverview ?? testAdminOverview,
       patched = patched ?? testPatchedOperation;

  final AdminOverview stubOverview;
  final RestaurantOperation patched;

  Failure? overviewFailure;
  Failure? patchFailure;

  int overviewCalls = 0;
  int patchCalls = 0;
  String? lastPatchedId;
  bool? lastAcceptingOrders;
  int? lastMinOrderXof;

  @override
  Future<Result<AdminOverview, Failure>> overview() async {
    overviewCalls++;
    final failure = overviewFailure;
    if (failure != null) return FailureResult<AdminOverview, Failure>(failure);
    return Success<AdminOverview, Failure>(stubOverview);
  }

  @override
  Future<Result<RestaurantOperation, Failure>> patchRestaurant(
    String id, {
    bool? acceptingOrders,
    String? name,
    int? minOrderXof,
  }) async {
    patchCalls++;
    lastPatchedId = id;
    lastAcceptingOrders = acceptingOrders;
    lastMinOrderXof = minOrderXof;
    final failure = patchFailure;
    if (failure != null) {
      return FailureResult<RestaurantOperation, Failure>(failure);
    }
    return Success<RestaurantOperation, Failure>(
      patched.copyWith(
        acceptingOrders: acceptingOrders ?? patched.acceptingOrders,
        minOrderXof: minOrderXof ?? patched.minOrderXof,
        name: name ?? patched.name,
      ),
    );
  }
}
