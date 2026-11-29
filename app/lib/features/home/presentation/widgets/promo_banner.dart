import 'package:flutter/material.dart';

import '../../../../core/i18n/i18n.dart';

class KimchiPromoBanner extends StatelessWidget {
  final int restaurantCount;
  final VoidCallback onTap;

  const KimchiPromoBanner({
    super.key,
    required this.restaurantCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Padding top de 28.0 pour laisser l'espace au dépassement de la mascotte en haut
      padding: const EdgeInsets.only(
        top: 28.0,
        bottom: 8.0,
        left: 16.0,
        right: 16.0,
      ),
      child: Stack(
        clipBehavior: Clip.none, // OBLIGATOIRE pour l'effet de débordement
        children: [
          // -------------------------------------------------------------
          // 1. CARTE DE FOND (SEULE DANS LE FLUX DE LAYOUT)
          // -------------------------------------------------------------
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16.0),
            decoration: BoxDecoration(
              color: const Color(0xFFFDF7F2), // Fond crème/sand
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFF0EBE8), width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Tag localisé (titre du catalogue)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFDECE9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    t('client.home.greeting').toUpperCase(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFD94F3D),
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                // Titre restraint à 50% de la largeur du Container parent
                FractionallySizedBox(
                  widthFactor: 0.50,
                  child: Text(
                    restaurantCount == 1
                        ? t('client.home.bannerNearbyOne')
                        : t('client.home.bannerNearbyMany', {
                            'count': restaurantCount,
                          }),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E1018),
                      height: 1.2,
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Bouton "Voir les menus"
                InkWell(
                  onTap: onTap,
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1018),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Text(
                          'Voir les menus',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(width: 4),
                        Icon(
                          Icons.arrow_forward,
                          size: 14,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // -------------------------------------------------------------
          // 2. MASCOTTE POSITIONNÉE EN OVERFLOW À DROITE
          // -------------------------------------------------------------
          Positioned(
            right: 0, // Totalement calée à droite
            top: -24, // Dépassement vers le haut de 24px
            bottom: -2, // S'aligne en bas de la carte
            width: 140, // Largeur fixe réservée à la mascotte sur la droite
            child: IgnorePointer(
              child: Image.asset(
                'assets/images/kimchi_mascot.png',
                fit: BoxFit.contain,
                alignment: Alignment.bottomRight,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
