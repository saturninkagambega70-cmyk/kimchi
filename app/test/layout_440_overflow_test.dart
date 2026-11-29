import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/app/client_shell.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/features/categories/presentation/screens/category_screen.dart';
import 'package:kimchi_client/features/home/presentation/screens/home_screen.dart';
import 'package:kimchi_client/features/restaurant/presentation/screens/restaurant_screen.dart';
import 'package:kimchi_client/features/search/presentation/screens/search_screen.dart';

import 'support/app_harness.dart';

/// Régression device Chrome mobile 440x956 : aucun RenderFlex ne doit déborder.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  final screens = <String, Widget>{
    'accueil': const HomeScreen(),
    'recherche': const SearchScreen(),
    'catégories': const CategoryScreen(slug: 'plats'),
    'restaurant': const RestaurantScreen(restaurantId: 'rest_chez_awa'),
    'shell': const ClientShell(),
  };

  for (final scale in [1.0, 1.35]) {
    for (final entry in screens.entries) {
      testWidgets('440x956 x$scale : aucun overflow sur ${entry.key}', (
        tester,
      ) async {
        tester.binding.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(
          () =>
              tester.binding.platformDispatcher.textScaleFactorTestValue = 1.0,
        );
        tester.view.physicalSize = const Size(440, 956);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        final harness = AppHarness();
        harness.registerGlobals();
        await tester.pumpWidget(
          harness.wrap(MaterialApp(home: Scaffold(body: entry.value))),
        );
        await tester.pumpAndSettle(const Duration(milliseconds: 100));
        final errors = <Object>[];
        Object? error;
        while ((error = tester.takeException()) != null) {
          errors.add(error!);
        }
        expect(errors, isEmpty, reason: errors.join('\n'));
        await harness.dispose();
      });
    }
  }
}
