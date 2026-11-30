import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/errors.dart';
import '../../domain/entities/order.dart';
import '../../domain/repositories/orders_repository.dart';

sealed class OrderDetailEvent extends Equatable {
  const OrderDetailEvent();

  @override
  List<Object?> get props => [];
}

final class OrderDetailOpened extends OrderDetailEvent {
  const OrderDetailOpened(this.orderId, {this.guestToken});

  final String orderId;

  /// Jeton opaque d'une commande passée sans compte. Quand il est présent,
  /// le suivi et l'annulation utilisent les routes `/orders/guest/*`.
  final String? guestToken;

  @override
  List<Object?> get props => [orderId, guestToken];
}

final class OrderDetailRefreshed extends OrderDetailEvent {
  const OrderDetailRefreshed();
}

final class OrderDetailPolled extends OrderDetailEvent {
  const OrderDetailPolled();
}

final class OrderCancelled extends OrderDetailEvent {
  const OrderCancelled({this.reason});

  final String? reason;

  @override
  List<Object?> get props => [reason];
}

final class OrderRated extends OrderDetailEvent {
  const OrderRated({required this.score, this.comment});

  final int score;
  final String? comment;

  @override
  List<Object?> get props => [score, comment];
}

enum OrderDetailStatus { initial, loading, content, failure }

enum OrderActionStatus { idle, working, success, failure }

final class OrderDetailState extends Equatable {
  const OrderDetailState({
    this.status = OrderDetailStatus.initial,
    this.order,
    this.failure,
    this.actionStatus = OrderActionStatus.idle,
    this.actionFailure,
    this.isGuest = false,
  });

  final OrderDetailStatus status;
  final Order? order;
  final Failure? failure;
  final OrderActionStatus actionStatus;
  final Failure? actionFailure;

  /// Vrai quand le suivi est ouvert via un jeton invité (pas de JWT).
  final bool isGuest;

  bool get notFound =>
      status == OrderDetailStatus.failure &&
      failure is ServerFailure &&
      (failure as ServerFailure).statusCode == 404;

  @override
  List<Object?> get props => [
    status,
    order,
    failure,
    actionStatus,
    actionFailure,
    isGuest,
  ];
}

/// Suivi de commande : GET `/orders/:id`, polling annulable, annulation et
/// notation. Aucun checkpoint n'est inventé : on affiche `statusHistory` brut.
class OrderDetailBloc extends Bloc<OrderDetailEvent, OrderDetailState> {
  OrderDetailBloc({
    required this.repository,
    this.pollInterval = const Duration(seconds: 10),
  }) : super(const OrderDetailState()) {
    on<OrderDetailOpened>(_onOpened);
    on<OrderDetailRefreshed>(_onRefreshed);
    on<OrderDetailPolled>(_onPolled);
    on<OrderCancelled>(_onCancelled);
    on<OrderRated>(_onRated);
  }

  final OrdersRepository repository;
  final Duration pollInterval;
  Timer? _pollTimer;
  String? _orderId;
  String? _guestToken;

  Future<void> _onOpened(
    OrderDetailOpened event,
    Emitter<OrderDetailState> emit,
  ) async {
    _orderId = event.orderId;
    _guestToken = event.guestToken;
    await _load(emit, showLoading: true);
    _startPolling();
  }

  Future<void> _onRefreshed(
    OrderDetailRefreshed event,
    Emitter<OrderDetailState> emit,
  ) async {
    await _load(emit, showLoading: true);
  }

  Future<void> _onPolled(
    OrderDetailPolled event,
    Emitter<OrderDetailState> emit,
  ) async {
    await _load(emit, showLoading: false);
  }

  Future<void> _load(
    Emitter<OrderDetailState> emit, {
    required bool showLoading,
  }) async {
    final id = _orderId;
    if (id == null || id.isEmpty) return;
    if (showLoading) {
      emit(
        OrderDetailState(
          status: OrderDetailStatus.loading,
          actionStatus: OrderActionStatus.idle,
          isGuest: _guestToken != null,
        ),
      );
    }
    final token = _guestToken;
    final result = token == null
        ? await repository.orderDetail(id)
        : await repository.guestOrderDetail(id, token);
    if (isClosed) return;
    result.when(
      success: (order) => emit(
        OrderDetailState(
          status: OrderDetailStatus.content,
          order: order,
          isGuest: token != null,
        ),
      ),
      failure: (failure) => emit(
        OrderDetailState(
          status: OrderDetailStatus.failure,
          order: state.order,
          failure: failure,
          isGuest: token != null,
        ),
      ),
    );
  }

  Future<void> _onCancelled(
    OrderCancelled event,
    Emitter<OrderDetailState> emit,
  ) async {
    final id = _orderId;
    final current = state.order;
    if (id == null || current == null || !current.canCancel) return;
    emit(state.copyWithAction(OrderActionStatus.working));
    final token = _guestToken;
    final result = token == null
        ? await repository.cancelOrder(id, reason: event.reason)
        : await repository.guestCancelOrder(
          id,
          token,
          reason: event.reason,
        );
    if (isClosed) return;
    result.when(
      success: (order) => emit(
        OrderDetailState(
          status: OrderDetailStatus.content,
          order: order,
          actionStatus: OrderActionStatus.success,
          isGuest: token != null,
        ),
      ),
      failure: (failure) => emit(
        state.copyWithAction(OrderActionStatus.failure, failure: failure),
      ),
    );
  }

  Future<void> _onRated(
    OrderRated event,
    Emitter<OrderDetailState> emit,
  ) async {
    final id = _orderId;
    final current = state.order;
    // La notation est réservée à un compte (JWT) : un invité ne peut pas noter.
    if (id == null || current == null || !current.canRate || state.isGuest) {
      return;
    }
    if (event.score < 1 || event.score > 5) {
      emit(
        state.copyWithAction(
          OrderActionStatus.failure,
          failure: const ServerFailure(
            'validation_error',
            statusCode: 422,
            code: 'validation',
            fieldErrors: [FieldError('score', 'out_of_range')],
          ),
        ),
      );
      return;
    }
    emit(state.copyWithAction(OrderActionStatus.working));
    final result = await repository.rateOrder(
      id,
      score: event.score,
      comment: event.comment,
    );
    if (isClosed) return;
    result.when(
      success: (order) => emit(
        OrderDetailState(
          status: OrderDetailStatus.content,
          order: order,
          actionStatus: OrderActionStatus.success,
        ),
      ),
      failure: (failure) => emit(
        state.copyWithAction(OrderActionStatus.failure, failure: failure),
      ),
    );
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(pollInterval, (_) {
      if (!isClosed) add(const OrderDetailPolled());
    });
  }

  @override
  Future<void> close() {
    _pollTimer?.cancel();
    _pollTimer = null;
    return super.close();
  }
}

extension _OrderDetailStateCopy on OrderDetailState {
  OrderDetailState copyWithAction(
    OrderActionStatus status, {
    Failure? failure,
  }) => OrderDetailState(
    status: this.status,
    order: order,
    failure: this.failure,
    actionStatus: status,
    actionFailure: failure,
    isGuest: isGuest,
  );
}
