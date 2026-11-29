import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../core/theme/kimchi_icons.dart';

import '../app/navigation.dart';
import '../core/error/errors.dart';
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

  FavoriteTarget? get _target {
    final restaurantId = widget.restaurantId;
    if (restaurantId != null && restaurantId.isNotEmpty) {
      return FavoriteTarget.restaurant(restaurantId);
    }
    final dishId = widget.dishId;
    if (dishId != null && dishId.isNotEmpty) return FavoriteTarget.dish(dishId);
    return null;
  }

  void _toggle() {
    final target = _target;
    if (target == null) return;
    context.read<FavoritesBloc>().add(FavoriteToggled(target));
    _pop.forward(from: 0);
  }

  /// Un échec (401, 403, 422, réseau, cache) reste invisible si l'on se
  /// contente du rollback optimiste : on l'annonce ici, au plus près du cœur.
  void _showFailure(BuildContext context, Failure failure) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    final requiresSignIn = failure is AuthFailure;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(_message(failure)),
          action: requiresSignIn
              ? SnackBarAction(
                  label: t('account.signIn'),
                  onPressed: () => openLogin(context),
                )
              : null,
        ),
      );
  }

  String _message(Failure failure) => switch (failure) {
    AuthFailure(statusCode: 401) => t('auth.errors.sessionExpired'),
    AuthFailure() => t('account.favoriteAuthRequired'),
    ServerFailure(statusCode: 422) =>
      '${t('account.favoriteInvalid')} ${failure.message}',
    NetworkFailure() => t('auth.errors.network'),
    CacheFailure() => t('account.favoriteCacheError'),
    _ => t('account.favoriteError'),
  };

  @override
  Widget build(BuildContext context) {
    final state = context.watch<FavoritesBloc>().state;
    final target = _target;
    final favorited = target == null
        ? false
        : target.restaurantId != null
        ? state.isRestaurantFavorite(target.restaurantId!)
        : state.isDishFavorite(target.menuItemId!);

    final filled = widget.variant == FavoriteVariant.filled;
    final bare = widget.variant == FavoriteVariant.bare;
    final background = favorited
        ? KimchiColors.primary
        : filled
        ? KimchiColors.sand
        : Colors.transparent;
    final iconColor = favorited && filled
        ? KimchiColors.ivory
        : favorited
        ? KimchiColors.primary
        : KimchiColors.inkSoft;

    return BlocListener<FavoritesBloc, FavoritesState>(
      listenWhen: (previous, current) =>
          target != null &&
          current.failedKey == target.key &&
          current.failure != null &&
          (previous.failedKey != current.failedKey ||
              previous.failure != current.failure),
      listener: (context, state) => _showFailure(context, state.failure!),
      child: Semantics(
        button: true,
        label: favorited
            ? t('account.removeFavorite')
            : t('account.addFavorite'),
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
              TweenSequenceItem(
                tween: Tween(begin: 1.08, end: 1.0),
                weight: 20,
              ),
            ]).animate(_pop),
            child: bare
                ? Icon(LucideIcons.heart, size: 22, color: iconColor)
                : Container(
                    width: filled ? 32 : 28,
                    height: filled ? 32 : 28,
                    decoration: BoxDecoration(
                      color: background,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Icon(
                      LucideIcons.heart,
                      size: filled ? 18 : 16,
                      color: iconColor,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
