import 'package:flutter/material.dart';
import 'package:kimchi_client/core/theme/kimchi_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/core/theme/app_theme.dart';
import 'package:kimchi_client/widgets/dish_card.dart';
import 'package:kimchi_client/widgets/favorite_button.dart';

import 'support/app_harness.dart';

/// DishCard — anatomie Uber Eats du rail « Commander a nouveau » :
/// titre, sous-titre gris, prix en accent + icone tag ; badge de note
/// uniquement si une note reelle est fournie (jamais inventee) ;
/// bouton like (coeur) au-dessus du bouton d'ajout rapide (+) ;
/// carte entiere tapable ; pas d'overflow a 320px.
Future<AppHarness> _pumpCard(WidgetTester tester, DishCard card) async {
  tester.view.physicalSize = const Size(320, 240);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final harness = AppHarness();
  harness.registerGlobals();
  await tester.pumpWidget(
    harness.wrap(
      MaterialApp(
        home: Scaffold(body: Center(child: card)),
      ),
      featureFixtures: false,
    ),
  );
  await tester.pump();
  return harness;
}

DishCard _card({
  String? dishId,
  String? rating,
  VoidCallback? onTap,
  VoidCallback? onQuickAdd,
  bool available = true,
}) => DishCard(
  photoAsset: null, // pas d'asset en test -> placeholder honnete
  title: 'Riz gras poulet',
  subtitle: 'Chez Awa • Il y a 2 jours',
  priceLabel: '2\u00A0500\u00A0FCFA',
  dishId: dishId,
  rating: rating,
  onTap: onTap ?? () {},
  onQuickAdd: onQuickAdd,
  available: available,
);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  testWidgets(
    'affiche titre, sous-titre et prix ; pas de badge de note sans donnee',
    (tester) async {
      final harness = await _pumpCard(tester, _card());
      expect(tester.takeException(), isNull);
      expect(find.text('Riz gras poulet'), findsOneWidget);
      expect(find.text('Chez Awa • Il y a 2 jours'), findsOneWidget);
      expect(find.text('2\u00A0500\u00A0FCFA'), findsOneWidget);
      expect(find.text('4.8'), findsNothing); // honnetete : jamais inventee
      expect(find.text(t('client.card.mediaPlaceholder')), findsOneWidget);
      expect(find.byType(FavoriteButton), findsNothing);
      await harness.dispose();
    },
  );

  testWidgets('badge de note circulaire des qu une note reelle existe', (
    tester,
  ) async {
    final harness = await _pumpCard(tester, _card(rating: '4.8'));
    expect(tester.takeException(), isNull);
    expect(find.text('4.8'), findsOneWidget);
    await harness.dispose();
  });

  testWidgets('plat épuisé : badge contrasté et aucun ajout rapide', (
    tester,
  ) async {
    var quickAdds = 0;
    final harness = await _pumpCard(
      tester,
      _card(
        dishId: 'item_awa_brochettes',
        available: false,
        onQuickAdd: () => quickAdds++,
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text(t('client.item.unavailable')), findsOneWidget);
    expect(
      tester.widget<Text>(find.text(t('client.item.unavailable'))).style?.color,
      KimchiColors.closedChipFg,
    );
    expect(find.byIcon(LucideIcons.plus), findsNothing);
    await tester.tap(find.byType(DishCard));
    await tester.pump();
    expect(quickAdds, 0);
    await harness.dispose();
  });

  testWidgets('le tap sur la carte declenche onTap', (tester) async {
    var tapped = false;
    final harness = await _pumpCard(tester, _card(onTap: () => tapped = true));
    await tester.tap(find.byType(DishCard));
    await tester.pump();
    expect(tapped, isTrue);
    await harness.dispose();
  });

  testWidgets('affiche le bouton favori au-dessus du bouton d ajout rapide', (
    tester,
  ) async {
    final harness = await _pumpCard(
      tester,
      _card(dishId: 'item_awa_riz_gras', onQuickAdd: () {}),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(FavoriteButton), findsOneWidget);
    expect(find.byIcon(LucideIcons.plus), findsOneWidget);

    final favoriteCenter = tester.getCenter(find.byType(FavoriteButton));
    final addCenter = tester.getCenter(find.byIcon(LucideIcons.plus));

    // Le bouton like est situe verticalement au-dessus du bouton +
    expect(favoriteCenter.dy, lessThan(addCenter.dy));
    // Les deux boutons sont alignes sur le meme axe horizontal
    expect((favoriteCenter.dx - addCenter.dx).abs(), lessThan(1.0));
    await harness.dispose();
  });

  testWidgets(
    'le tap sur le bouton favori bascule le favori sans declencher onTap de la carte',
    (tester) async {
      var cardTapped = false;
      final harness = await _pumpCard(
        tester,
        _card(
          dishId: 'item_awa_riz_gras',
          onTap: () => cardTapped = true,
          onQuickAdd: () {},
        ),
      );

      expect(
        harness.favoritesBloc.state.isDishFavorite('item_awa_riz_gras'),
        isFalse,
      );

      await tester.tap(find.byType(FavoriteButton));
      await tester.pump();

      expect(
        harness.favoritesBloc.state.isDishFavorite('item_awa_riz_gras'),
        isTrue,
      );
      expect(cardTapped, isFalse);
      await harness.dispose();
    },
  );
}
