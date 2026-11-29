import 'package:equatable/equatable.dart';

import '../../../../core/error/errors.dart';
import '../../../restaurant_space/domain/entities/restaurant_operation.dart';
import '../../domain/entities/admin_overview.dart';

enum AdminStatus { initial, loading, content, failure }

final class AdminState extends Equatable {
  const AdminState({
    this.status = AdminStatus.initial,
    this.overview,
    this.operation,
    this.failure,
    this.pending = false,
  });

  final AdminStatus status;
  final AdminOverview? overview;
  final RestaurantOperation? operation;
  final Failure? failure;

  /// Vrai pendant un PATCH restaurant en cours.
  final bool pending;

  bool get isPatching => pending;
  bool get isEmpty => status == AdminStatus.content && overview == null;

  AdminState copyWith({
    AdminStatus? status,
    AdminOverview? overview,
    RestaurantOperation? operation,
    Failure? failure,
    bool? pending,
    bool clearFailure = false,
    bool clearOperation = false,
  }) => AdminState(
    status: status ?? this.status,
    overview: overview ?? this.overview,
    operation: clearOperation ? null : operation ?? this.operation,
    failure: clearFailure ? null : failure ?? this.failure,
    pending: pending ?? this.pending,
  );

  @override
  List<Object?> get props => [status, overview, operation, failure, pending];
}
