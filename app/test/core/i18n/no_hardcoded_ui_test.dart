import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Régression : les écrans corrigés après l'issue #9 ne doivent plus contenir
/// de texte français codé en dur (le switch EN doit tout traduire) ni d'horaire
/// inventé (FR-08 : aucune donnée simulée).
void main() {
  const files = [
    'lib/features/onboarding/presentation/screens/onboarding_screen.dart',
    'lib/features/home/presentation/widgets/promo_banner.dart',
    'lib/features/home/presentation/screens/home_screen.dart',
    'lib/features/restaurant/presentation/screens/restaurant_screen.dart',
  ];

  const literals = [
    "BON APPÉTIT",
    'restaurants près de chez vous',
    'Livraison dès 1 000 FCFA · Ouverts maintenant',
    '8h à 22h',
    'Aucun plat ne correspond à votre recherche',
    'Essayez un autre terme ou explorez les catégories',
    'Découvrir Kimchi',
    'Créer un compte',
  ];

  test('aucune chaîne FR en dur dans les écrans i18n', () {
    for (final file in files) {
      final source = File(file).readAsStringSync();
      for (final literal in literals) {
        expect(
          source.contains(literal),
          isFalse,
          reason: '$file contient encore "$literal"',
        );
      }
    }
  });
}
