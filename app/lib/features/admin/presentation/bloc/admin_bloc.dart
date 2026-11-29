import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/errors.dart';
import '../../../restaurant_space/domain/entities/restaurant_operation.dart';
import '../../domain/entities/admin_overview.dart';
import '../../domain/repositories/admin_repository.dart';
import 'admin_event.dart';
import 'admin_state.dart';

export 'admin_event.dart';
export 'admin_state.dart';

/// Vue d'ensemble et réglages restaurant de l'administrateur.
class AdminBloc extends Bloc<AdminEvent, AdminState> {
  AdminBloc({required this.repository}) : super(const AdminState()) {
    on<AdminStarted>(_onStarted);
    on<AdminRefreshed>(_onRefreshed);
    on<AdminRestaurantPatched>(_onPatched);
  }

  final AdminRepository repository;

  Future<void> _onStarted(AdminStarted event, Emitter<AdminState> emit) async {
    await _load(emit);
  }

  Future<void> _onRefreshed(
    AdminRefreshed event,
    Emitter<AdminState> emit,
  ) async {
    await _load(emit);
  }

  Future<void> _load(Emitter<AdminState> emit) async {
    emit(state.copyWith(status: AdminStatus.loading, clearFailure: true));
    final result = await repository.overview();
    if (isClosed) return;

    switch (result) {
      case Success<AdminOverview, Failure>(:final value):
        emit(
          AdminState(
            status: AdminStatus.content,
            overview: value,
            operation: state.operation,
          ),
        );
      case FailureResult<AdminOverview, Failure>(:final failure):
        emit(
          AdminState(
            status: state.overview == null
                ? AdminStatus.failure
                : AdminStatus.content,
            overview: state.overview,
            operation: state.operation,
            failure: failure,
          ),
        );
    }
  }

  Future<void> _onPatched(
    AdminRestaurantPatched event,
    Emitter<AdminState> emit,
  ) async {
    if (state.pending) return;
    emit(state.copyWith(pending: true, clearFailure: true));

    final result = await repository.patchRestaurant(
      event.id,
      acceptingOrders: event.acceptingOrders,
      minOrderXof: event.minOrderXof,
    );
    if (isClosed) return;

    switch (result) {
      case Success<RestaurantOperation, Failure>(:final value):
        emit(state.copyWith(pending: false, operation: value));
      case FailureResult<RestaurantOperation, Failure>(:final failure):
        emit(state.copyWith(pending: false, failure: failure));
    }
  }
}
