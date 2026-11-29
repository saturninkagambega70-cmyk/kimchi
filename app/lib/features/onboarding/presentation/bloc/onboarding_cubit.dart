import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/onboarding_storage.dart';

final class OnboardingState extends Equatable {
  const OnboardingState({
    this.onboarded = false,
    this.zoneId = OnboardingStorage.defaultZoneId,
  });

  final bool onboarded;
  final String zoneId;

  @override
  List<Object?> get props => [onboarded, zoneId];
}

/// Flag local d'onboarding + zone choisie (BR-09 : l'invité entre sans compte).
/// Persistance via [OnboardingStorage] ; l'API n'est pas impliquée.
class OnboardingCubit extends Cubit<OnboardingState> {
  OnboardingCubit({required this.storage}) : super(const OnboardingState());

  final OnboardingStorage storage;

  Future<void> load() async {
    final onboarded = await storage.readOnboarded();
    final zoneId = await storage.readZoneId();
    if (!isClosed) {
      emit(OnboardingState(onboarded: onboarded, zoneId: zoneId));
    }
  }

  Future<void> selectZone(String id) async {
    if (id.trim().isEmpty || id == state.zoneId) return;
    emit(state.copyWith(zoneId: id));
    await storage.writeZoneId(id);
  }

  Future<void> completeOnboarding() async {
    if (state.onboarded) return;
    emit(state.copyWith(onboarded: true));
    await storage.writeOnboarded(true);
  }

  Future<void> restart() async {
    emit(const OnboardingState());
    await storage.writeOnboarded(false);
  }
}

extension on OnboardingState {
  OnboardingState copyWith({bool? onboarded, String? zoneId}) =>
      OnboardingState(
        onboarded: onboarded ?? this.onboarded,
        zoneId: zoneId ?? this.zoneId,
      );
}
