import '../../../core/error/errors.dart';
import '../domain/entities/restaurant_detail.dart';
import '../domain/repositories/restaurant_repository.dart';
import 'restaurant_remote_data_source.dart';

class RestaurantRepositoryImpl implements RestaurantRepository {
  const RestaurantRepositoryImpl(this._remote);

  final RestaurantRemoteDataSource _remote;

  static const _malformed = ServerFailure(
    'Réponse API invalide',
    statusCode: 200,
    code: 'malformed_response',
  );
  static const _notFound = ServerFailure(
    'Plat introuvable',
    statusCode: 404,
    code: 'not_found',
  );

  @override
  Future<Result<RestaurantDetail, Failure>> detail(String restaurantId) async {
    try {
      return Success<RestaurantDetail, Failure>(
        await _remote.detail(restaurantId),
      );
    } on Failure catch (failure) {
      return FailureResult<RestaurantDetail, Failure>(failure);
    } on FormatException catch (_) {
      return const FailureResult<RestaurantDetail, Failure>(_malformed);
    }
  }

  @override
  Future<Result<ItemDetail, Failure>> item(
    String itemId, {
    String? restaurantId,
  }) async {
    try {
      final owner = restaurantId ?? await _remote.restaurantIdOfItem(itemId);
      if (owner == null || owner.isEmpty) {
        return const FailureResult<ItemDetail, Failure>(_notFound);
      }
      final detail = await _remote.detail(owner);
      for (final item in detail.items) {
        if (item.id == itemId) {
          return Success<ItemDetail, Failure>(
            ItemDetail(item: item, restaurant: detail.restaurant),
          );
        }
      }
      return const FailureResult<ItemDetail, Failure>(_notFound);
    } on Failure catch (failure) {
      return FailureResult<ItemDetail, Failure>(failure);
    } on FormatException catch (_) {
      return const FailureResult<ItemDetail, Failure>(_malformed);
    }
  }
}
