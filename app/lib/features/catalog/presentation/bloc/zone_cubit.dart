import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/errors.dart';
import '../../domain/entities/catalog_entities.dart';
import '../../domain/repositories/catalog_repository.dart';

final class ZoneState extends Equatable {
  const ZoneState({
    this.status = ZoneStatus.initial,
    this.zones = const <Zone>[],
    this.failure,
  });

  final ZoneStatus status;
  final List<Zone> zones;
  final Failure? failure;

  @override
  List<Object?> get props => [status, zones, failure];
}

enum ZoneStatus { initial, loading, content, failure }

/// Zones de livraison (`GET /zones`) — utilisées par l'onboarding. Le UI
/// conserve son rendu : en échec, l'écran retombe sur les trois zones connues
/// du catalogue local, sans afficher d'erreur bloquante.
class ZoneCubit extends Cubit<ZoneState> {
  ZoneCubit({required this.repository}) : super(const ZoneState());

  final CatalogRepository repository;

  Future<void> load() async {
    emit(state.copyWith(status: ZoneStatus.loading));
    final result = await repository.zones();
    emit(
      result.when(
        success: (zones) => ZoneState(status: ZoneStatus.content, zones: zones),
        failure: (failure) =>
            ZoneState(status: ZoneStatus.failure, failure: failure),
      ),
    );
  }
}

extension on ZoneState {
  ZoneState copyWith({
    ZoneStatus? status,
    List<Zone>? zones,
    Failure? failure,
  }) => ZoneState(
    status: status ?? this.status,
    zones: zones ?? this.zones,
    failure: failure,
  );
}
