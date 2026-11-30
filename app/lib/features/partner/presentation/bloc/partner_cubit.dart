import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/errors.dart';
import '../../domain/entities/partner_request.dart';
import '../../domain/repositories/partner_repository.dart';

enum PartnerStatus { initial, loading, success, failure }

final class PartnerState extends Equatable {
  const PartnerState({
    this.status = PartnerStatus.initial,
    this.request,
    this.failure,
  });

  final PartnerStatus status;
  final PartnerRequest? request;
  final Failure? failure;

  @override
  List<Object?> get props => [status, request, failure];
}

/// Une seule demande par compte ; le retry réutilise la dernière saisie.
class PartnerCubit extends Cubit<PartnerState> {
  PartnerCubit({required this.repository}) : super(const PartnerState());

  final PartnerRepository repository;

  PartnerRequestInput? _lastInput;

  Future<void> submit(PartnerRequestInput input) async {
    _lastInput = input;
    emit(const PartnerState(status: PartnerStatus.loading));
    final result = await repository.submit(input);
    result.when(
      success: (request) =>
          emit(PartnerState(status: PartnerStatus.success, request: request)),
      failure: (failure) =>
          emit(PartnerState(status: PartnerStatus.failure, failure: failure)),
    );
  }

  Future<void> loadMine() async {
    emit(const PartnerState(status: PartnerStatus.loading));
    final result = await repository.mine();
    result.when(
      success: (request) => emit(
        request == null
            ? const PartnerState(status: PartnerStatus.initial)
            : PartnerState(status: PartnerStatus.success, request: request),
      ),
      failure: (failure) =>
          emit(PartnerState(status: PartnerStatus.failure, failure: failure)),
    );
  }

  Future<void> retry() async {
    final input = _lastInput;
    if (input != null) {
      await submit(input);
      return;
    }
    await loadMine();
  }
}
