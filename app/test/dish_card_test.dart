import 'package:flutter/material.dart';
import 'package:kimchi_client/core/theme/kimchi_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/core/state/app_state.dart';
import 'package:kimchi_client/widgets/dish_card.dart';
import 'package:kimchi_client/widgets/favorite_button.dart';

/// DishCard — anatomie Uber Eats du rail « Commander a nouveau » :
/// titre, sous-titre gris, prix en accent + icone tag ; badge de note
/// uniquement si une note reelle est fournie (jamais inventee) ;
/// bouton like (coeur) au-dessus du bouton d'ajout rapide (+) ;
/// carte entiere tapable ; pas d'overflow a 320px.
Future<AppState?> _pumpCard(
  WidgetTester tester,
  DishCard card, {
  AppState? state,
}) async {
  tester.view.physicalSize = const Size(320, 240);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final appState = state ?? (card.dishId != null ? AppState() : null);
  final widget = MaterialApp(
    home: Scaffold(body: Center(child: card)),
  );
  await tester.pumpWidget(
    appState != null
        ? ChangeNotifierProvider<AppState>.value(
            value: appState,
            child: widget,
          )
        : widget,
  );
  await tester.pump();
  return appState;
}

DishCard _card({
  String? dishId,
  String? rating,
  VoidCallback? onTap,
  VoidCallback? onQuickAdd,
}) => DishCard(
  photoAsset: null, // pas d'asset en test -> placeholder honnete
  title: 'Riz gras poulet',
  subtitle: 'Chez Awa • Il y a 2 jours',
  priceLabel: '2\u00A0500\u00A0FCFA',
  dishId: dishId,
  rating: rating,
  onTap: onTap ?? () {},
  onQuickAdd: onQuickAdd,
);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await I18n.load();
  });

  testWidgets(
    'affiche titre, sous-titre et prix ; pas de badge de note sans donnee',
    (tester) async {
      await _pumpCard(tester, _card());
      expect(tester.takeException(), isNull);
      expect(find.text('Riz gras poulet'), findsOneWidget);
      expect(find.text('Chez Awa • Il y a 2 jours'), findsOneWidget);
      expect(find.text('2\u00A0500\u00A0FCFA'), findsOneWidget);
      expect(find.text('4.8'), findsNothing); // honnetete : jamais inventee
      expect(find.text(t('client.card.mediaPlaceholder')), findsOneWidget);
      expect(find.byType(FavoriteButton), findsNothing);
    },
  );

  testWidgets('badge de note circulaire des qu une note reelle existe', (
    tester,
  ) async {
    await _pumpCard(tester, _card(rating: '4.8'));
    expect(tester.takeException(), isNull);
    expect(find.text('4.8'), findsOneWidget);
  });

  testWidgets('le tap sur la carte declenche onTap', (tester) async {
    var tapped = false;
    await _pumpCard(tester, _card(onTap: () => tapped = true));
    await tester.tap(find.byType(DishCard));
    await tester.pump();
    expect(tapped, isTrue);
  });

  testWidgets(
    'affiche le bouton favori au-dessus du bouton d ajout rapide',
    (tester) async {
      final state = await _pumpCard(
        tester,
        _card(
          dishId: 'item_awa_riz_gras',
          onQuickAdd: () {},
        ),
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
      state?.dispose();
    },
  );

  testWidgets(
    'le tap sur le bouton favori bascule le favori sans declencher onTap de la carte',
    (tester) async {
      var cardTapped = false;
      final state = await _pumpCard(
        tester,
        _card(
          dishId: 'item_awa_riz_gras',
          onTap: () => cardTapped = true,
          onQuickAdd: () {},
        ),
      );

      expect(state!.isFavoriteDish('item_awa_riz_gras'), isFalse);

      await tester.tap(find.byType(FavoriteButton));
      await tester.pump();

      expect(state.isFavoriteDish('item_awa_riz_gras'), isTrue);
      expect(cardTapped, isFalse);
      state.dispose();
    },
  );
}
