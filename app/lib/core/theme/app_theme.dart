import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Kimchi design system — porte depuis `kimchi-client-web/src/app/globals.css`
/// (source unique web). Palette chaude, plate, editoriale. Pas de degrade
/// decoratif. Rayons generereux, ombres a peine presentes.
abstract final class KimchiColors {
  static const deep = Color(0xFF24121F);
  static const primary = Color(0xFFCB181D);
  static const accent = Color(0xFFE5484D);
  static const ivory = Color(0xFFFFFFFF);
  static const surface = Color(0xFFFFFFFF);
  static const ink = Color(0xFF211F1D);
  static const inkSoft = Color(0xFF756D68);
  static const success = Color(0xFF2E7D58);
  static const sand = Color(0xFFF5F5F5);
  static const sandStrong = Color(0xFFE5E5E5);

  /// Fond d'écran blanc accessible — blanc cassé neutre : assez blanc pour
  /// lire comme du blanc, assez teinté pour détacher les cartes surface
  /// (blanc pur) et valider le contraste.
  static const backgroundWarm = Color(0xFFFFFFFF);

  /// Chips statut restaurant — pastels (ajoutés pour la fiche restaurant).
  static const openChipBg = Color(0xFFE6F4EA);
  static const openChipFg = Color(0xFF137333);
  static const closedChipBg = Color(0xFFFCE8E6);
  static const closedChipFg = Color(0xFFC5221F);

  /// Point GPS « votre position » sur la carte : bleu, distinct du repère
  /// de livraison rouge [primary]. Jeton unique, jamais de couleur en dur
  /// dans les widgets.
  static const gps = Color(0xFF1A73E8);
}

/// Rayons (globals.css `--radius-*`). sm 8 · md 12 · lg 16 · xl 20 · 2xl 24 · 3xl 28.
abstract final class KimchiRadius {
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const x2l = 24.0;
  static const x3l = 28.0;
}

/// Ombres plates et chaudes (rgb(36 18 31 / ...) — la teinte `kimchi-deep`).
abstract final class KimchiShadows {
  static final card = [
    BoxShadow(
      offset: const Offset(0, 1),
      blurRadius: 2,
      color: const Color(0xFF24121F).withValues(alpha: 0.05),
    ),
    BoxShadow(
      offset: const Offset(0, 4),
      blurRadius: 16,
      color: const Color(0xFF24121F).withValues(alpha: 0.06),
    ),
  ];

  static final lift = [
    BoxShadow(
      offset: const Offset(0, 2),
      blurRadius: 4,
      color: const Color(0xFF24121F).withValues(alpha: 0.06),
    ),
    BoxShadow(
      offset: const Offset(0, 12),
      blurRadius: 32,
      color: const Color(0xFF24121F).withValues(alpha: 0.10),
    ),
  ];

  static final dock = [
    BoxShadow(
      offset: const Offset(0, 8),
      blurRadius: 32,
      color: const Color(0xFF24121F).withValues(alpha: 0.30),
    ),
    BoxShadow(
      offset: const Offset(0, 2),
      blurRadius: 8,
      color: const Color(0xFF24121F).withValues(alpha: 0.18),
    ),
  ];
}

/// Echelle typo web : Plus Jakarta Sans, titres serres quand ils grandissent.
/// h1 32/40 w600 (-2%) · h2 24/32 w600 (-1,5%) · body 16/24 · caption 12/16 (+1%).
class KimchiTheme {
  static ThemeData light() {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: KimchiColors.backgroundWarm,
      colorScheme: base.colorScheme.copyWith(
        primary: KimchiColors.primary,
        onPrimary: Colors.white,
        secondary: KimchiColors.sand,
        onSecondary: KimchiColors.ink,
        surface: KimchiColors.surface,
        onSurface: KimchiColors.ink,
        error: KimchiColors.primary,
        tertiary: KimchiColors.accent,
        outline: KimchiColors.sandStrong,
      ),
      textTheme: GoogleFonts.plusJakartaSansTextTheme(
        base.textTheme,
      ).apply(bodyColor: KimchiColors.ink, displayColor: KimchiColors.ink),
      splashFactory: NoSplash.splashFactory,
      // Le retour visuel est notre propre scale au pointer-down (web: active:scale).
      highlightColor: Colors.transparent,
      dividerColor: KimchiColors.sandStrong,
    );
  }

  /// h1 — `--text-h1` (2rem/2.5rem, w600, -0.02em).
  static const h1 = TextStyle(
    fontSize: 32,
    height: 40 / 32,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.64,
    color: KimchiColors.ink,
  );

  /// h2 — `--text-h2` (1.5rem/2rem, w600, -0.015em).
  static const h2 = TextStyle(
    fontSize: 24,
    height: 32 / 24,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.36,
    color: KimchiColors.ink,
  );

  /// h3 — titre de section dans une page (Favoris, Historique, Adresses du
  /// profil) : nettement plus leger que les titres de page h1/h2 — la
  /// structure doit garder la vedette. 1.125rem/1.5rem, w600, -0.015em.
  static const h3 = TextStyle(
    fontSize: 18,
    height: 24 / 18,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.27,
    color: KimchiColors.ink,
  );

  /// body — `--text-body` (1rem/1.5rem).
  static const body = TextStyle(
    fontSize: 16,
    height: 24 / 16,
    color: KimchiColors.ink,
  );

  /// caption — `--text-caption` (0.75rem/1rem, +0.01em).
  static const caption = TextStyle(
    fontSize: 12,
    height: 16 / 12,
    letterSpacing: 0.12,
    color: KimchiColors.inkSoft,
  );

  /// cardTitle — Titre de carte plat ou restaurant (15px, w700).
  static const cardTitle = TextStyle(
    fontSize: 15,
    height: 20 / 15,
    fontWeight: FontWeight.w700,
    color: KimchiColors.ink,
  );

  /// cardSubtitle — Sous-titre ou detail de carte (12px, w400).
  static const cardSubtitle = TextStyle(
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w400,
    color: KimchiColors.inkSoft,
  );

  /// price — Prix principal en accent terracotta (14px, w800).
  static const price = TextStyle(
    fontSize: 14,
    height: 18 / 14,
    fontWeight: FontWeight.w800,
    color: KimchiColors.primary,
  );

  /// priceSmall — Prix compact ou rail horizontal (12px, w700).
  static const priceSmall = TextStyle(
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w700,
    color: KimchiColors.primary,
  );

  /// badge — Badge circulaire de note ou statut (11px, w600).
  static const badge = TextStyle(
    fontSize: 11,
    height: 14 / 11,
    fontWeight: FontWeight.w600,
    color: KimchiColors.deep,
  );
}
