import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/data/menu_browse.dart';

/// Régression des sous-filtres « Plats cuisinés » : la catégorie d'origine ne
/// doit pas classer un plat (Tô sous Grillades), et la boulangerie ne doit pas
/// fuir dans « Local » (Baguette tradition).
void main() {
  test('Tô traditionnel est Local, même rangé sous Grillades', () {
    expect(
      classifyMenuSubCategory(
        'Tô traditionnel',
        'Tô de mil sauce gombo fraîche.',
        'Grillades',
      ),
      'Local',
    );
  });

  test('les grillades réelles restent classées Grillades', () {
    expect(
      classifyMenuSubCategory(
        'Brochettes (3 pièces)',
        'Brochettes de bœuf grillé.',
        'Plats',
      ),
      'Grillades',
    );
  });

  test('page Plats : ni baguette, ni confusion Grillades/Local', () {
    final page = categoryPageData('plats', 'ouaga-2000');
    expect(page, isNotNull);
    final byId = <String, CategoryDishItem>{
      for (final entry in page!.items) entry.item.id: entry,
    };

    expect(byId.containsKey('item_awa_baguette'), isFalse);
    expect(byId['item_baobab_to']?.subCategory, 'Local');
    expect(byId['item_awa_brochettes']?.subCategory, 'Grillades');
    expect(byId['item_awa_alloco']?.subCategory, 'Fritures & Accompagnements');
    expect(
      page.subCategories
          .where((sub) => sub != 'Tous')
          .every((sub) => page.items.any((entry) => entry.subCategory == sub)),
      isTrue,
      reason: 'aucun sous-filtre annoncé ne doit être vide',
    );
  });
}
