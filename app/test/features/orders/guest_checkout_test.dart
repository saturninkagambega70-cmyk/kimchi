import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/network/api_client.dart';
import 'package:kimchi_client/core/network/token_storage.dart';
import 'package:kimchi_client/features/orders/data/orders_remote_data_source.dart';
import 'package:kimchi_client/features/orders/data/orders_repository_impl.dart';
import 'package:kimchi_client/features/orders/domain/entities/order.dart';
import 'package:kimchi_client/features/orders/presentation/bloc/checkout_bloc.dart';
import 'package:kimchi_client/features/orders/presentation/bloc/order_detail_bloc.dart';

import '../../support/api_json_fakes.dart' as api;
import '../../support/orders_fakes.dart';

/// Adaptateur hors ligne dédié au parcours invité : il vérifie surtout que le
/// jeton opaque voyage dans `X-Guest-Token` et jamais dans l'URL ni le body.
class _GuestAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final path = options.uri.path;
    Object body;
    if (path.endsWith('/orders/guest') && options.method == 'POST') {
      body = <String, dynamic>{
        'data': api.apiOrderJson(),
        'guestToken': 'guest-token-abc',
      };
    } else if (path.contains('/orders/guest/') &&
        path.endsWith('/cancel')) {
      body = <String, dynamic>{
        'data': api.apiOrderJson()
          ..['status'] = 'cancelled',
      };
    } else if (path.contains('/orders/guest/')) {
      body = <String, dynamic>{'data': api.apiOrderJson()};
    } else if (path.endsWith('/auth/claim')) {
      body = <String, dynamic>{'claimed': 2};
    } else {
      body = <String, dynamic>{'data': api.apiOrderJson()};
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: const <String, List<String>>{
        'content-type': <String>['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

CreateOrderInput _draft({String? contactName, String? contactPhone}) =>
    CreateOrderInput(
      restaurantId: api.apiRestaurantId,
      items: [
        CreateOrderItem(
          menuItemId: api.apiMenuItemId,
          qty: 1,
        ),
      ],
      fulfillmentMode: FulfillmentMode.delivery,
      address: 'Portail rouge',
      paymentMethod: PaymentMethod.mobileMoney,
      contactName: contactName,
      contactPhone: contactPhone ?? '+22670123456',
    );

void main() {
  group('Checkout invité — contrat HTTP', () {
    late _GuestAdapter adapter;
    late ApiClient client;
    late InMemoryTokenStorage storage;
    late OrdersRepositoryImpl repository;

    setUp(() {
      adapter = _GuestAdapter();
      storage = InMemoryTokenStorage();
      client = ApiClient(
        baseUrl: 'http://localhost:4000',
        tokenStorage: storage,
        httpClientAdapter: adapter,
      );
      repository = OrdersRepositoryImpl(
        OrdersRemoteDataSource(client),
        tokenStorage: storage,
      );
    });

    test('POST /orders/guest : token renvoyé et mémorisé', () async {
      final result = await repository.createGuestOrder(_draft(contactName: 'Awa'));
      expect(result.isSuccess, isTrue);
      final guest = result.valueOrNull!;
      expect(guest.accessToken, 'guest-token-abc');
      // Le jeton n'est jamais une donnée de la commande sérialisée au client.
      expect((await storage.readGuestOrderTokens()).values, contains(guest.accessToken));
      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.uri.path, '/api/v1/orders/guest');
      expect(request.headers[OrdersRemoteDataSource.guestTokenHeader], isNull);
    });

    test('GET et cancel : jeton dans X-Guest-Token, pas dans l’URL', () async {
      await repository.guestOrderDetail(api.apiOrderId, 'guest-token-abc');
      await repository.guestCancelOrder(
        api.apiOrderId,
        'guest-token-abc',
        reason: 'Retard',
      );
      for (final request in adapter.requests) {
        expect(
          request.headers[OrdersRemoteDataSource.guestTokenHeader],
          'guest-token-abc',
        );
        expect(request.uri.queryParameters, isEmpty);
      }
      expect(adapter.requests.last.data, {'reason': 'Retard'});
    });

    test('claim : renvoie le nombre de commandes récupérées et purge le stockage',
        () async {
      await storage.saveGuestOrderToken(api.apiOrderId, 'guest-token-abc');
      final result = await repository.claimGuestOrders(<String>[
        'guest-token-abc',
      ]);
      expect(result.valueOrNull, 2);
      expect(await storage.readGuestOrderTokens(), isEmpty);
      expect(adapter.requests.single.uri.path, '/api/v1/auth/claim');
    });
  });

  group('CheckoutBloc — parcours invité', () {
    test('succès : une commande par restaurant, avec son jeton', () async {
      final repository = StubOrdersRepository();
      final bloc = CheckoutBloc(repository: repository);
      final done = bloc.stream.firstWhere((s) => s.status == CheckoutStatus.success);
      bloc.add(CheckoutSubmittedAllAsGuest([_draft(contactName: 'Awa')]));
      final state = await done;
      expect(repository.guestCreateCalls, 1);
      expect(state.orders, hasLength(1));
      expect(state.guestTokens.values, hasLength(1));
      expect(state.guestTokens.values.first, startsWith('guest-token-'));
      await bloc.close();
    });

    test('contact manquant : 422 par champ, aucune commande créée', () async {
      final repository = StubOrdersRepository();
      final bloc = CheckoutBloc(repository: repository);
      final done = bloc.stream.firstWhere((s) => s.status == CheckoutStatus.failure);
      bloc.add(CheckoutSubmittedAllAsGuest([_draft(contactName: null)]));
      final state = await done;
      expect(repository.guestCreateCalls, 0);
      expect(state.fieldError('contactName'), isNotNull);
      await bloc.close();
    });
  });

  group('OrderDetailBloc — suivi invité', () {
    test('ouverture/annulation passent par la route invitée, notation refusée',
        () async {
      final repository = StubOrdersRepository();
      final bloc = OrderDetailBloc(
        repository: repository,
        pollInterval: const Duration(hours: 1),
      );
      final opened = bloc.stream.firstWhere(
        (s) => s.status == OrderDetailStatus.content,
      );
      bloc.add(const OrderDetailOpened('order_1', guestToken: 'guest-token-abc'));
      final state = await opened;
      expect(state.isGuest, isTrue);
      expect(repository.guestDetailCalls, 1);
      expect(repository.detailCalls, 0);

      final cancelled = bloc.stream.firstWhere(
        (s) => s.actionStatus == OrderActionStatus.success,
      );
      bloc.add(const OrderCancelled());
      await cancelled;
      expect(repository.guestCancelCalls, 1);
      expect(repository.cancelCalls, 0);

      bloc.add(const OrderRated(score: 5));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(repository.rateCalls, 0);
      await bloc.close();
    });
  });
}
