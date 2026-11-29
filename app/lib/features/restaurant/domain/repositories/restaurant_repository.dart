import '../../../../core/error/errors.dart';
import '../entities/restaurant_detail.dart';

abstract class RestaurantRepository {
  Future<Result<RestaurantDetail, Failure>> detail(String restaurantId);

  /// L'API n'expose pas de route item global : le détail est extrait du menu
  /// du restaurant (fourni ou retrouvé via la liste paginée).
  Future<Result<ItemDetail, Failure>> item(
    String itemId, {
    String? restaurantId,
  });
}
