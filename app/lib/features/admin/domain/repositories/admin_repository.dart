import '../../../../core/error/errors.dart';
import '../../../restaurant_space/domain/entities/restaurant_operation.dart';
import '../entities/admin_overview.dart';

/// Contrat Dart pur de l'espace admin : vue d'ensemble et réglages d'un
/// restaurant (domain → domain autorisé pour [RestaurantOperation]).
abstract interface class AdminRepository {
  Future<Result<AdminOverview, Failure>> overview();

  Future<Result<RestaurantOperation, Failure>> patchRestaurant(
    String id, {
    bool? acceptingOrders,
    String? name,
    int? minOrderXof,
  });
}
