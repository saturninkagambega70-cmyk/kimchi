import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/models/models.dart';

final class ReviewState extends Equatable {
  const ReviewState(this.reviewsByRestaurant);

  final Map<String, List<RestaurantReview>> reviewsByRestaurant;

  List<RestaurantReview> reviewsOf(String restaurantId) => List.unmodifiable(
    reviewsByRestaurant[restaurantId] ?? const <RestaurantReview>[],
  );

  double? averageStars(String restaurantId) {
    final reviews = reviewsByRestaurant[restaurantId];
    if (reviews == null || reviews.isEmpty) return null;
    return reviews.fold<int>(0, (sum, r) => sum + r.stars) / reviews.length;
  }

  @override
  List<Object?> get props => [reviewsByRestaurant];
}

/// Avis locaux de l'ancien prototype : l'API ne note que des commandes
/// livrées (`POST /orders/:id/rating`), pas un restaurant directement. Aucun
/// statut de commande ni checkpoint n'est simulé ici.
class ReviewCubit extends Cubit<ReviewState> {
  ReviewCubit() : super(const ReviewState(<String, List<RestaurantReview>>{}));

  void rate(
    String restaurantId, {
    required String accountKey,
    required int stars,
    String? comment,
  }) {
    if (accountKey.trim().isEmpty) return;
    final next = Map<String, List<RestaurantReview>>.from(
      state.reviewsByRestaurant,
    );
    final list = List<RestaurantReview>.of(next[restaurantId] ?? const []);
    list.removeWhere((r) => r.accountPhone == accountKey);
    final trimmed = comment?.trim() ?? '';
    list.add(
      RestaurantReview(
        accountPhone: accountKey,
        stars: stars.clamp(1, 5),
        comment: trimmed.length > 280 ? trimmed.substring(0, 280) : trimmed,
        at: DateTime.now(),
      ),
    );
    next[restaurantId] = List.unmodifiable(list);
    emit(ReviewState(next));
  }
}
