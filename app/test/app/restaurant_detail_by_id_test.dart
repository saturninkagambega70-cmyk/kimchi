import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/features/restaurant/domain/entities/restaurant_detail.dart';
import 'package:kimchi_client/features/restaurant/domain/repositories/restaurant_repository.dart';
import 'package:kimchi_client/features/restaurant/presentation/bloc/restaurant_bloc.dart';
import 'package:kimchi_client/features/restaurant/presentation/screens/restaurant_screen.dart';

import '../support/api_json_fakes.dart';
import '../support/app_harness.dart';

/// Bug 2 : la carte API expose `_id` (ObjectId). L'ID transmis à la fiche doit
/// être exactement celui de l'API, et « Réessayer » doit rejouer la MÊME
/// requête quand le premier chargement a échoué (state sans détail).
class _FlakyRestaurantRepository implements RestaurantRepository {
  final List<String> detailCalls = <String>[];

  @override
  Future<Result<RestaurantDetail, Failure>> detail(String restaurantId) async {
    detailCalls.add(restaurantId);
    if (detailCalls.length == 1) {
      return FailureResult<RestaurantDetail, Failure>(
        const NetworkFailure(message: 'network_error'),
      );
    }
    return Success<RestaurantDetail, Failure>(apiRestaurantDetailEntity());
  }

  @override
  Future<Result<ItemDetail, Failure>> item(
    String itemId, {
    String? restaurantId,
  }) async => Success<ItemDetail, Failure>(
    ItemDetail(item: apiMenuItemEntity(), restaurant: apiRestaurantEntity()),
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  testWidgets('carte API → fiche par ObjectId, retry honnête', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final repository = _FlakyRestaurantRepository();
    final harness = AppHarness();
    harness.registerGlobals();

    await tester.pumpWidget(
      harness.wrap(
        BlocProvider<RestaurantBloc>(
          create: (_) =>
              RestaurantBloc(repository: repository)
                ..add(RestaurantOpened(apiRestaurantId)),
          child: const MaterialApp(
            home: RestaurantScreen(restaurantId: apiRestaurantId),
          ),
        ),
        restaurantId: apiRestaurantId,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(repository.detailCalls, [apiRestaurantId]);
    expect(find.text(t('client.detail.notFound')), findsOneWidget);
    expect(find.text(t('auth.retry')), findsOneWidget);

    await tester.tap(find.text(t('auth.retry')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(repository.detailCalls, [apiRestaurantId, apiRestaurantId]);
    expect(find.text('Chez Awa'), findsWidgets);
    expect(find.text('Riz gras'), findsWidgets);
    expect(find.text(t('client.detail.notFound')), findsNothing);
    expect(tester.takeException(), isNull);

    await harness.dispose();
  });
}
