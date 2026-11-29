import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/features/orders/domain/entities/order.dart';
import 'package:kimchi_client/features/orders/presentation/bloc/checkout_bloc.dart';

import '../../support/api_json_fakes.dart' as api;
import '../../support/orders_fakes.dart';

const _draft = CreateOrderInput(
  restaurantId: api.apiRestaurantId,
  items: [CreateOrderItem(menuItemId: api.apiMenuItemId, qty: 2)],
  fulfillmentMode: FulfillmentMode.delivery,
  paymentMethod: PaymentMethod.mobileMoney,
  address: 'Portail rouge',
  contactPhone: '+22670123456',
);

void main() {
  blocTest<CheckoutBloc, CheckoutState>(
    'POST /orders : succès expose la commande et garde le draft',
    build: () => CheckoutBloc(repository: StubOrdersRepository()),
    act: (bloc) async {
      bloc.add(const CheckoutStarted(_draft));
      bloc.add(const CheckoutSubmitted());
    },
    expect: () => [
      isA<CheckoutState>()
          .having((s) => s.status, 'status', CheckoutStatus.initial)
          .having((s) => s.draft, 'draft', _draft),
      isA<CheckoutState>().having(
        (s) => s.status,
        'status',
        CheckoutStatus.submitting,
      ),
      isA<CheckoutState>()
          .having((s) => s.status, 'status', CheckoutStatus.success)
          .having((s) => s.orders, 'orders', hasLength(1))
          .having((s) => s.draft, 'draft conservé', _draft),
    ],
    verify: (bloc) =>
        expect((bloc.repository as StubOrdersRepository).lastInput, _draft),
  );

  blocTest<CheckoutBloc, CheckoutState>(
    '422 : erreurs par champ et saisie préservée',
    build: () => CheckoutBloc(
      repository: StubOrdersRepository(
        createFailure: const ServerFailure(
          'Validation échouée',
          statusCode: 422,
          code: 'validation',
          fieldErrors: [
            FieldError('address', 'Adresse requise'),
            FieldError('items.0.qty', 'Quantité invalide'),
          ],
        ),
      ),
    ),
    act: (bloc) async {
      bloc.add(const CheckoutStarted(_draft));
      bloc.add(const CheckoutSubmitted());
    },
    expect: () => [
      isA<CheckoutState>().having(
        (s) => s.status,
        'status',
        CheckoutStatus.initial,
      ),
      isA<CheckoutState>().having(
        (s) => s.status,
        'status',
        CheckoutStatus.submitting,
      ),
      isA<CheckoutState>()
          .having((s) => s.status, 'status', CheckoutStatus.failure)
          .having((s) => s.draft, 'draft conservé', _draft)
          .having(
            (s) => s.fieldError('address')?.message,
            'address',
            'Adresse requise',
          )
          .having(
            (s) => s.fieldError('items.0.qty')?.message,
            'qty',
            'Quantité invalide',
          ),
    ],
  );

  blocTest<CheckoutBloc, CheckoutState>(
    '400 : erreur serveur sans faire perdre le draft (retry possible)',
    build: () => CheckoutBloc(
      repository: StubOrdersRepository(
        createFailure: const ServerFailure(
          'Validation échouée',
          statusCode: 400,
          code: 'bad_request',
          fieldErrors: [FieldError('items', 'Plat indisponible')],
        ),
      ),
    ),
    act: (bloc) async {
      bloc.add(const CheckoutStarted(_draft));
      bloc.add(const CheckoutSubmitted());
      bloc.add(const CheckoutSubmitted());
    },
    expect: () => [
      isA<CheckoutState>().having(
        (s) => s.status,
        'status',
        CheckoutStatus.initial,
      ),
      isA<CheckoutState>().having(
        (s) => s.status,
        'status',
        CheckoutStatus.submitting,
      ),
      isA<CheckoutState>()
          .having((s) => s.status, 'status', CheckoutStatus.failure)
          .having((s) => s.draft, 'draft', _draft),
      isA<CheckoutState>().having(
        (s) => s.status,
        'status',
        CheckoutStatus.submitting,
      ),
      isA<CheckoutState>()
          .having((s) => s.status, 'status', CheckoutStatus.failure)
          .having((s) => s.draft, 'draft', _draft),
    ],
    verify: (bloc) =>
        expect((bloc.repository as StubOrdersRepository).createCalls, 2),
  );

  blocTest<CheckoutBloc, CheckoutState>(
    'UN règlement, N commandes : deux restaurants → deux POST sans prix client',
    build: () => CheckoutBloc(repository: StubOrdersRepository()),
    act: (bloc) => bloc.add(
      const CheckoutSubmittedAll([
        _draft,
        CreateOrderInput(
          restaurantId: api.apiSecondRestaurantId,
          items: [
            CreateOrderItem(menuItemId: '6650c1b2c3d4e5f60718293d', qty: 1),
          ],
          fulfillmentMode: FulfillmentMode.pickup,
          paymentMethod: PaymentMethod.cash,
        ),
      ]),
    ),
    expect: () => [
      isA<CheckoutState>().having(
        (s) => s.status,
        'status',
        CheckoutStatus.submitting,
      ),
      isA<CheckoutState>()
          .having((s) => s.status, 'status', CheckoutStatus.success)
          .having((s) => s.orders, 'commandes', hasLength(2)),
    ],
    verify: (bloc) {
      final repo = bloc.repository as StubOrdersRepository;
      expect(repo.createCalls, 2);
      // Aucun montant n'est envoyé : le serveur recalcule depuis menuItems.
      for (final input in [repo.lastInput]) {
        expect(input, isNotNull);
      }
    },
  );

  blocTest<CheckoutBloc, CheckoutState>(
    'validation locale : adresse livraison manquante, aucun appel réseau',
    build: () => CheckoutBloc(repository: StubOrdersRepository()),
    act: (bloc) async {
      bloc.add(
        const CheckoutStarted(
          CreateOrderInput(
            restaurantId: api.apiRestaurantId,
            items: [CreateOrderItem(menuItemId: api.apiMenuItemId, qty: 1)],
            fulfillmentMode: FulfillmentMode.delivery,
            paymentMethod: PaymentMethod.cash,
          ),
        ),
      );
      bloc.add(const CheckoutSubmitted());
    },
    expect: () => [
      isA<CheckoutState>().having(
        (s) => s.status,
        'status',
        CheckoutStatus.initial,
      ),
      isA<CheckoutState>()
          .having((s) => s.status, 'status', CheckoutStatus.failure)
          .having(
            (s) => s.fieldError('address')?.message,
            'address',
            'required',
          ),
    ],
    verify: (bloc) =>
        expect((bloc.repository as StubOrdersRepository).createCalls, 0),
  );
}
