import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/kimchi_icons.dart';

import '../../../../app/shell_cubit.dart';
import '../../../../core/theme/app_theme.dart';
import '../cart.dart';
import '../../../../core/utils/money.dart';
import '../../../../widgets/press_scale.dart';
import '../../../../app/navigation.dart';

/// CartFloater — popup flottante glassmorphism au-dessus du dock — portage de
/// `cart-floater.tsx`. Mene a l'onglet Commandes (le panier y est le brouillon).
class CartFloater extends StatelessWidget {
  const CartFloater({super.key});

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartCubit>().state;
    final count = cart.itemCount;
    if (count == 0) return const SizedBox.shrink();

    return PressScale(
      onTap: () {
        // Ferme un takeover (fiche plat) s'il masque le shell, puis
        // affiche l'onglet Commandes ou vit le panier brouillon.
        Navigator.of(context, rootNavigator: true).maybePop();
        openTab(context, ShellCubit.tabOrders);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: KimchiColors.surface.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withValues(alpha: 0.80)),
          boxShadow: KimchiShadows.lift,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$count plat${count > 1 ? 's' : ''} dans le panier',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: KimchiColors.ink,
                    ),
                  ),
                  Text.rich(
                    TextSpan(
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: KimchiColors.inkSoft,
                      ),
                      children: [
                        TextSpan(
                          text: 'Voir la commande',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: KimchiColors.primary,
                          ),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Text(
              formatXof(cart.subtotalXof),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: KimchiColors.primary,
              ),
            ),
            const SizedBox(width: 10),
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: KimchiColors.primary,
                shape: BoxShape.circle,
                boxShadow: KimchiShadows.card,
              ),
              child: const Icon(
                LucideIcons.chevronRight,
                size: 16,
                color: KimchiColors.ivory,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
