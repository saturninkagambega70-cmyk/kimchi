import 'package:flutter/material.dart';
import '../core/theme/kimchi_icons.dart';

/// Mapping categorie → icone — portage de `components/kimchi/category-icon.tsx`.
/// Les icones Material sont choisies au plus pres des Lucide originales ;
/// l'ordre des mots-cles est preserve.
IconData categoryIcon(String name) {
  final n = name.toLowerCase();
  if (RegExp(r'^tous|^toutes').hasMatch(n)) return LucideIcons.layoutGrid;
  if (RegExp(r'alimentation|epicerie|marché').hasMatch(n)) {
    return LucideIcons.store;
  }
  if (RegExp(r'poulet|chicken').hasMatch(n)) return LucideIcons.drumstick;
  if (RegExp(r'grill|brais').hasMatch(n)) return LucideIcons.flame;
  if (RegExp(r'pizza').hasMatch(n)) return LucideIcons.pizza;
  if (RegExp(r'burger').hasMatch(n)) return LucideIcons.sandwich;
  if (RegExp(r'sandwich|shawarma|tacos').hasMatch(n)) {
    return LucideIcons.sandwich;
  }
  if (RegExp(r'attiéké|attieke').hasMatch(n)) {
    return LucideIcons.utensilsCrossed;
  }
  if (RegExp(r'local|tradition|tô|to\b|riz|sauce|plat').hasMatch(n)) {
    return LucideIcons.soup;
  }
  if (RegExp(r'salade|crudité').hasMatch(n)) return LucideIcons.leaf;
  if (RegExp(r'végétarien|vegetarien|légume').hasMatch(n)) {
    return LucideIcons.salad;
  }
  if (RegExp(
    r'poisson|fish|capitaine|tilapia|fruits de mer|crevette|gamba|crabe',
  ).hasMatch(n)) {
    return LucideIcons.fish;
  }
  if (RegExp(r'viande|bœuf|boeuf|brochette|mouton|agneau').hasMatch(n)) {
    return LucideIcons.beef;
  }
  if (RegExp(r'soda|cola|fanta|fraîch|fraich').hasMatch(n)) {
    return LucideIcons.cupSoda;
  }
  if (RegExp(r'boisson|jus|bissap|gingembre|drink').hasMatch(n)) {
    return LucideIcons.glassWater;
  }
  if (RegExp(r'café|coffee|thé|petit-déj').hasMatch(n)) {
    return LucideIcons.coffee;
  }
  if (RegExp(r'dessert|glace|douceur').hasMatch(n)) return LucideIcons.iceCream;
  if (RegExp(r'viennoiserie|pain|boulangerie|croissant|beignet').hasMatch(n)) {
    return LucideIcons.croissant;
  }
  if (RegExp(r'gâteau|cake|pâtisserie').hasMatch(n)) return LucideIcons.cake;
  if (RegExp(r'soupe|ragout').hasMatch(n)) return LucideIcons.soup;
  if (RegExp(r'pâtes|pates|nouille').hasMatch(n)) return LucideIcons.wheat;
  if (RegExp(r'friture|frite|alloco|alocs').hasMatch(n)) {
    return LucideIcons.flame;
  }
  if (RegExp(r'accompagnement').hasMatch(n)) return LucideIcons.utensilsCrossed;
  return LucideIcons.utensilsCrossed;
}
