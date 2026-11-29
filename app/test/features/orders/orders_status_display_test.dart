import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/core/models/models.dart' as legacy;
import 'package:kimchi_client/core/utils/dates.dart';
import 'package:kimchi_client/features/auth/domain/entities/auth_session.dart';
import 'package:kimchi_client/features/orders/domain/entities/order.dart';
import 'package:kimchi_client/features/orders/presentation/screens/order_detail_screen.dart';
import 'package:kimchi_client/features/orders/presentation/screens/orders_screen.dart';
import 'package:kimchi_client/features/orders/presentation/bloc/order_detail_bloc.dart';
import 'package:kimchi_client/features/orders/presentation/bloc/orders_bloc.dart';
import 'package:kimchi_client/features/orders/presentation/order_view_adapters.dart';
import 'package:kimchi_client/features/orders/presentation/widgets/order_views.dart';

import '../../support/app_harness.dart';
import '../../support/orders_fakes.dart';

/// Régression : une commande annulée par le client n'est pas un refus du
/// restaurant, et aucun montant ne reste affiché comme « détenu/sécurisé ».
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  const cancelledLabel = 'Annulée';
  const refusedLabel = 'Refusée par le restaurant';

  test('mapping des statuts : cancelled ≠ rejected/refused', () {
    expect(OrderStatus.cancelled.labelKey, 'client.orders.status.cancelled');
    expect(t(OrderStatus.cancelled.labelKey), cancelledLabel);
    expect(t('client.orders.status.rejected'), refusedLabel);
    expect(t('client.orders.status.refused'), refusedLabel);

    // Le pont vers les vues historiques garde la distinction.
    expect(OrderStatus.cancelled.legacyStatus, legacy.OrderStatus.cancelled);
    expect(
      legacy.OrderStatus.cancelled.labelKey,
      'client.orders.status.cancelled',
    );
    expect(
      legacy.OrderStatus.declined.labelKey,
      'client.orders.status.rejected',
    );

    expect(OrderStatus.cancelled.fundsHeld, isFalse);
    expect(legacy.OrderStatus.cancelled.fundsHeld, isFalse);
    expect(legacy.OrderStatus.declined.fundsHeld, isFalse);
    expect(OrderStatus.placed.fundsHeld, isTrue);
  });

  testWidgets('badge du refus restaurant reste distinct de l\'annulation', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: OrderStatusBadge(status: legacy.OrderStatus.declined),
      ),
    );
    expect(find.text(refusedLabel), findsOneWidget);
    expect(find.text(cancelledLabel), findsNothing);
  });

  testWidgets('liste /orders : annulée sans fonds détenus ni escrow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final harness = AppHarness(
      user: const AuthUser(id: 'user_1', email: 'a@b.c', name: 'Client'),
      orders: _StaticOrdersBloc([
        testPlacedOrder.copyWithStatus(OrderStatus.cancelled),
      ]),
    );
    addTearDown(harness.dispose);
    harness.registerGlobals();
    await tester.pumpWidget(
      harness.wrap(const MaterialApp(home: OrdersScreen())),
    );
    await tester.pump();
    // Stagger démarre son animation via un timer à 0 ms.
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text(cancelledLabel), findsOneWidget);
    expect(find.text(refusedLabel), findsNothing);
    expect(find.textContaining(t('client.orders.held')), findsNothing);
    expect(find.textContaining('Montant sécurisé'), findsNothing);
    expect(
      find.textContaining(formatDateTime(DateTime(2026, 11, 29, 12, 0))),
      findsOneWidget,
    );
  });

  testWidgets('liste /orders : une commande en cours garde ses fonds détenus', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final harness = AppHarness(
      user: const AuthUser(id: 'user_1', email: 'a@b.c', name: 'Client'),
      orders: _StaticOrdersBloc([testPlacedOrder]),
    );
    addTearDown(harness.dispose);
    harness.registerGlobals();
    await tester.pumpWidget(
      harness.wrap(const MaterialApp(home: OrdersScreen())),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.textContaining(t('client.orders.held')), findsOneWidget);
    expect(find.textContaining('Montant sécurisé'), findsOneWidget);
    expect(find.text(cancelledLabel), findsNothing);
  });

  testWidgets('détail /orders : annulée sans bandeau Montant sécurisé', (
    tester,
  ) async {
    final order = testPlacedOrder.copyWithStatus(OrderStatus.cancelled);
    await tester.pumpWidget(
      BlocProvider<OrderDetailBloc>.value(
        value: _StaticDetailBloc(order),
        child: const MaterialApp(home: OrderDetailScreen(orderId: 'order_1')),
      ),
    );
    await tester.pump();

    expect(find.text(cancelledLabel), findsOneWidget);
    expect(find.text(refusedLabel), findsNothing);
    expect(find.byType(SecuredMoney), findsNothing);
    expect(find.textContaining('Montant sécurisé'), findsNothing);
  });
}

class _StaticOrdersBloc extends OrdersBloc {
  _StaticOrdersBloc(List<Order> orders)
    : super(
        repository: EmptyOrdersRepository(),
        pollInterval: const Duration(minutes: 10),
      ) {
    emit(
      OrdersState(
        status: OrdersStatus.content,
        orders: orders,
        total: orders.length,
      ),
    );
  }
}

class _StaticDetailBloc extends OrderDetailBloc {
  _StaticDetailBloc(Order order)
    : super(
        repository: EmptyOrdersRepository(),
        pollInterval: const Duration(minutes: 10),
      ) {
    emit(OrderDetailState(status: OrderDetailStatus.content, order: order));
  }
}
