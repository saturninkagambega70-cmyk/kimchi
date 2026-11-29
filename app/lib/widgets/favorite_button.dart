import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../core/theme/kimchi_icons.dart';

import '../core/i18n/i18n.dart';
import '../core/theme/app_theme.dart';
import '../features/favorites/domain/entities/favorite.dart';
import '../features/favorites/presentation/bloc/favorites_bloc.dart';
import 'press_scale.dart';

/// Bouton coeur — portage de `favorite-button.tsx`. Le pop de confirmation est
/// le seul moment « bounce » du design system (ease-bounce, momentum de
/// succes). Variante `bare` : icône nue (coeur plein/contour arrondi, 22)
/// pour les cartes restaurant restructurées — infos dans le bloc blanc.
class FavoriteButton extends StatefulWidget {
  const FavoriteButton({
    super.key,
    this.restaurantId,
    this.dishId,
    this.variant = FavoriteVariant.filled,
  });

  final String? restaurantId;
  final String? dishId;
  final FavoriteVariant variant;

  @override
  State<FavoriteButton> createState() => _FavoriteButtonState();
}

enum FavoriteVariant { filled, ghost, bare }

class _FavoriteButtonState extends State<FavoriteButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pop;

  @override
  void initState() {
    super.initState();
    _pop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  void _toggle() {
    final target = widget.restaurantId != null
        ? FavoriteTarget.restaurant(widget.restaurantId!)
        : widget.dishId != null
        ? FavoriteTarget.dish(widget.dishId!)
        : null;
    if (target == null) return;
    context.read<FavoritesBloc>().add(FavoriteToggled(target));
    _pop.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<FavoritesBloc>().state;
    final favorited = widget.restaurantId != null
        ? state.isRestaurantFavorite(widget.restaurantId!)
        : widget.dishId != null && state.isDishFavorite(widget.dishId!);

    final filled = widget.variant == FavoriteVariant.filled;
    final bare = widget.variant == FavoriteVariant.bare;
    final background = filled ? KimchiColors.sand : Colors.transparent;

    return Semantics(
      button: true,
      label: favorited ? t('account.removeFavorite') : t('account.addFavorite'),
      child: PressScale(
        onTap: _toggle,
        child: ScaleTransition(
          scale: TweenSequence<double>([
            TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.9), weight: 30),
            TweenSequenceItem(
              tween: Tween(
                begin: 0.9,
                end: 1.08,
              ).chain(CurveTween(curve: Curves.easeOutBack)),
              weight: 50,
            ),
            TweenSequenceItem(tween: Tween(begin: 1.08, end: 1.0), weight: 20),
          ]).animate(_pop),
          child: bare
              ? Icon(
                  favorited ? LucideIcons.heart : LucideIcons.heart,
                  size: 22,
                  color: favorited
                      ? KimchiColors.primary
                      : KimchiColors.inkSoft,
                )
              : Container(
                  width: filled ? 32 : 28,
                  height: filled ? 32 : 28,
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Icon(
                    favorited ? LucideIcons.heart : LucideIcons.heart,
                    size: filled ? 18 : 16,
                    color: favorited
                        ? KimchiColors.primary
                        : KimchiColors.inkSoft,
                  ),
                ),
        ),
      ),
    );
  }
}
