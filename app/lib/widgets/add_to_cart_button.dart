import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../core/theme/kimchi_icons.dart';

import '../core/i18n/i18n.dart';
import '../core/models/models.dart';
import '../core/theme/app_theme.dart';
import '../features/cart/presentation/cart.dart';
import 'press_scale.dart';

/// Bouton d'ajout au panier unifie — design system Kimchi :
/// - [AddToCartButton.pill] : Pilule d'ajout textuelle (« Ajouter » -> « Ajouté » 1,5s).
/// - [AddToCartButton.icon] : Bouton circulaire compact (+) pour rails et cartes denses.
class AddToCartButton extends StatefulWidget {
  const AddToCartButton.pill({super.key, required this.item})
    : onTap = null,
      tooltip = null,
      isIconVariant = false;

  const AddToCartButton.icon({super.key, required this.onTap, this.tooltip})
    : item = null,
      isIconVariant = true;

  final MenuItemModel? item;
  final VoidCallback? onTap;
  final String? tooltip;
  final bool isIconVariant;

  @override
  State<AddToCartButton> createState() => _AddToCartButtonState();
}

class _AddToCartButtonState extends State<AddToCartButton> {
  bool _justAdded = false;

  void _addPill() {
    final item = widget.item;
    if (item == null || !item.available || _justAdded) return;
    context.read<CartCubit>().add(cartLineFromMenuItem(item));
    setState(() => _justAdded = true);
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _justAdded = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isIconVariant) {
      final callback = widget.onTap ?? () {};
      final label = widget.tooltip ?? t('client.card.quickAdd');
      return Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: callback,
          child: Tooltip(
            message: label,
            child: Container(
              width: 28,
              height: 28,
              decoration: const BoxDecoration(
                color: KimchiColors.primary,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                LucideIcons.plus,
                size: 18,
                color: KimchiColors.ivory,
              ),
            ),
          ),
        ),
      );
    }
    return Semantics(
      button: true,
      label: _justAdded ? t('client.item.added') : t('client.detail.add'),
      child: PressScale(
        onTap: _addPill,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: _justAdded ? KimchiColors.success : KimchiColors.primary,
            borderRadius: BorderRadius.circular(999),
            boxShadow: KimchiShadows.card,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _justAdded ? LucideIcons.check : LucideIcons.plus,
                size: 14,
                color: KimchiColors.ivory,
              ),
              const SizedBox(width: 4),
              Text(
                _justAdded ? t('client.item.added') : t('client.detail.add'),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: KimchiColors.ivory,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
