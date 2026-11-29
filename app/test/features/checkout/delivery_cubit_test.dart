import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/features/checkout/presentation/bloc/delivery_cubit.dart';

void main() {
  blocTest<DeliveryCubit, DeliveryState>(
    'adresse texte seule : gate satisfait sans pin, frais de zone affichés',
    build: () => DeliveryCubit(),
    act: (cubit) => cubit.setAddress(
      '12 rue des Bananes, Ouaga 2000',
      restaurantIds: const ['rest_chez_awa'],
    ),
    expect: () => [
      isA<DeliveryState>()
          .having((s) => s.hasDeliveryAddress, 'adresse', isTrue)
          .having((s) => s.pin, 'pin optionnel', isNull)
          .having((s) => s.fees['rest_chez_awa'], 'frais', 1000),
    ],
    verify: (cubit) =>
        expect(cubit.groupValid('rest_chez_awa', subtotalXof: 50000), isTrue),
  );

  blocTest<DeliveryCubit, DeliveryState>(
    'pin hors zone reste bloqué même avec une adresse texte',
    build: () => DeliveryCubit(),
    act: (cubit) {
      cubit.setAddress('Portail rouge', restaurantIds: const ['rest_chez_awa']);
      cubit.confirmDeliveryLocation(
        lat: 13.5,
        lng: -2.0,
        landmark: 'Portail rouge',
        restaurantIds: const ['rest_chez_awa'],
      );
    },
    verify: (cubit) =>
        expect(cubit.groupValid('rest_chez_awa', subtotalXof: 50000), isFalse),
  );
}
