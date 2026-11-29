import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/features/onboarding/data/onboarding_storage.dart';
import 'package:kimchi_client/features/onboarding/presentation/bloc/onboarding_cubit.dart';

void main() {
  group('OnboardingCubit', () {
    test('load() hydrate le flag local et la zone choisie', () async {
      final storage = InMemoryOnboardingStorage(
        onboarded: true,
        zoneId: 'ouaga-2000',
      );
      final cubit = OnboardingCubit(storage: storage);
      addTearDown(cubit.close);

      expect(cubit.state.onboarded, isFalse);
      await cubit.load();
      expect(cubit.state.onboarded, isTrue);
      expect(cubit.state.zoneId, 'ouaga-2000');
    });

    blocTest<OnboardingCubit, OnboardingState>(
      'selectZone() met à jour le state et persiste la zone',
      build: () => OnboardingCubit(storage: InMemoryOnboardingStorage()),
      act: (cubit) => cubit.selectZone('zone-2'),
      expect: () => [
        isA<OnboardingState>()
            .having((s) => s.zoneId, 'zoneId', 'zone-2')
            .having((s) => s.onboarded, 'onboarded', isFalse),
      ],
      verify: (cubit) async {
        expect(await cubit.storage.readZoneId(), 'zone-2');
      },
    );

    blocTest<OnboardingCubit, OnboardingState>(
      'completeOnboarding() écrit le flag une seule fois',
      build: () => OnboardingCubit(storage: InMemoryOnboardingStorage()),
      act: (cubit) async {
        await cubit.completeOnboarding();
        await cubit.completeOnboarding();
      },
      expect: () => [
        isA<OnboardingState>().having((s) => s.onboarded, 'onboarded', isTrue),
      ],
      verify: (cubit) async {
        expect(await cubit.storage.readOnboarded(), isTrue);
      },
    );

    test('restart() efface le flag local', () async {
      final storage = InMemoryOnboardingStorage(onboarded: true);
      final cubit = OnboardingCubit(storage: storage);
      addTearDown(cubit.close);

      await cubit.load();
      await cubit.restart();

      expect(cubit.state.onboarded, isFalse);
      expect(storage.onboarded, isFalse);
    });
  });
}
