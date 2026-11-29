import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/kimchi_icons.dart';

import '../../../catalog/presentation/catalog_ui.dart';
import '../../../restaurant/presentation/bloc/item_bloc.dart';
import '../../../../core/error/errors.dart';
import '../../../../core/i18n/i18n.dart';
import '../../../../core/models/models.dart';
import '../../../../app/navigation.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../../widgets/empty_state.dart';
import '../../../../widgets/favorite_button.dart';
import '../../../../widgets/press_scale.dart';
import '../../../cart/presentation/cart.dart';
import '../../../cart/presentation/widgets/cart_floater.dart';

/// Fiche plat (style Glovo/UberEats) — portage de `items/[itemId]/page.tsx` :
/// hero immersif avec actions flottantes, vraies infos du plat + badges, carte
/// restaurant cliquable, note de commande et barre sticky. Les ingredients
/// affiches sont ceux reels du seed — la section est masquee s'ils manquent.
class ItemScreen extends StatefulWidget {
  const ItemScreen({
    super.key,
    required this.itemId,
    this.restaurantId,
    this.fromRestaurant = false,
  });

  final String itemId;
  final String? restaurantId;
  final bool fromRestaurant;

  @override
  State<ItemScreen> createState() => _ItemScreenState();
}

class _ItemScreenState extends State<ItemScreen> {
  int _qty = 1;
  final _noteController = TextEditingController();
  bool _justAdded = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _add(MenuItemModel item) {
    if (!item.available || _justAdded) return;
    final note = _noteController.text.trim().isEmpty
        ? null
        : _noteController.text.trim();
    context.read<CartCubit>().add(
      cartLineFromMenuItem(item, quantity: _qty, note: note),
    );
    setState(() => _justAdded = true);
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _justAdded = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final blocState = context.watch<ItemBloc>().state;
    if (blocState.status == ItemStatus.loading ||
        blocState.status == ItemStatus.initial) {
      return const Scaffold(
        backgroundColor: KimchiColors.ivory,
        body: Center(
          child: CircularProgressIndicator(color: KimchiColors.primary),
        ),
      );
    }
    if (blocState.status == ItemStatus.failure || blocState.detail == null) {
      final failure = blocState.failure;
      final notFound = failure is ServerFailure && failure.statusCode == 404;
      return Scaffold(
        backgroundColor: KimchiColors.ivory,
        body: Center(
          child: EmptyState(
            icon: LucideIcons.utensilsCrossed,
            // Un plat introuvable n'est pas un restaurant introuvable : le
            // message suit la vraie cause du bloc.
            title: notFound
                ? t('client.item.notFound')
                : t('auth.errors.server'),
            action: TextButton(
              onPressed: () => context.read<ItemBloc>().add(
                ItemOpened(widget.itemId, restaurantId: widget.restaurantId),
              ),
              child: Text(
                t('auth.retry'),
                style: const TextStyle(
                  color: KimchiColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      );
    }
    final detail = blocState.detail!;
    final item = itemToUi(detail.item);
    final restaurant = restaurantToUi(detail.restaurant);

    return Scaffold(
      backgroundColor: KimchiColors.ivory,
      body: Stack(
        children: [
          Column(
            children: [
              _Hero(item: item, restaurant: restaurant),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 120),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Titre + description.
                      Text(
                        item.name,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                          color: KimchiColors.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.description,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 22 / 14,
                          color: KimchiColors.inkSoft,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Badges : prepa reelle. La note n'existe pas dans les
                      // donnees — jamais de « ★ - », aucune note inventee
                      // (meme regle d'honnetete que partout dans l'app).
                      Wrap(
                        spacing: 8,
                        children: [
                          _Badge(
                            icon: LucideIcons.clock,
                            iconColor: KimchiColors.primary,
                            label: t('client.item.prepIn', {
                              'min': restaurant.prepTimeMin,
                            }),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Carte restaurant partenaire.
                      _RestaurantRow(
                        restaurant: restaurant,
                        zoneId: currentZoneId(),
                        fromRestaurant: widget.fromRestaurant,
                      ),
                      const SizedBox(height: 16),

                      // Ingredients reels uniquement — masque si absents.
                      if (item.ingredients != null &&
                          item.ingredients!.isNotEmpty) ...[
                        Text(
                          t('client.item.ingredients'),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: KimchiColors.ink,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final ingredient in item.ingredients!)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: KimchiColors.sand,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  ingredient,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: KimchiColors.ink,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 20),
                      ],

                      // Note de commande (280 caracteres max, comme le web).
                      Text(
                        t('client.item.noteLabel'),
                        style: KimchiTheme.body.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _noteController,
                        maxLength: 280,
                        maxLines: 2,
                        style: const TextStyle(
                          fontSize: 14,
                          color: KimchiColors.ink,
                        ),
                        decoration: InputDecoration(
                          hintText: t('client.item.notePlaceholder'),
                          hintStyle: const TextStyle(
                            fontSize: 13,
                            color: KimchiColors.inkSoft,
                          ),
                          counterStyle: const TextStyle(
                            color: KimchiColors.inkSoft,
                            fontSize: 11,
                          ),
                          filled: true,
                          fillColor: KimchiColors.surface,
                          contentPadding: const EdgeInsets.all(12),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              KimchiRadius.lg,
                            ),
                            borderSide: const BorderSide(
                              color: KimchiColors.sandStrong,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              KimchiRadius.lg,
                            ),
                            borderSide: const BorderSide(
                              color: KimchiColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              _OrderBar(
                priceXof: item.priceXof,
                available: item.available,
                qty: _qty,
                justAdded: _justAdded,
                onDecrease: () => setState(() => _qty = (_qty - 1).clamp(1, 9)),
                onIncrease: () => setState(() => _qty = (_qty + 1).clamp(1, 9)),
                onAdd: () => _add(item),
              ),
            ],
          ),
          // Popup commande rapide — la fiche est un takeover (rootNavigator)
          // donc le CartFloater du shell est masque : on l'affiche ici,
          // juste au-dessus de la barre de commande.
          if (context.watch<CartCubit>().state.isNotEmpty)
            const Positioned(
              left: 16,
              right: 16,
              bottom: 88,
              child: CartFloater(),
            ),
        ],
      ),
    );
  }
}

/// Hero immersif h-72 avec retour verre, favori et badge indisponible.
class _Hero extends StatelessWidget {
  const _Hero({required this.item, required this.restaurant});

  final MenuItemModel item;
  final RestaurantModel restaurant;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 288,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (item.photoAsset != null)
            Image.asset(item.photoAsset!, fit: BoxFit.cover)
          else
            const ColoredBox(
              color: KimchiColors.sand,
              child: Center(
                child: Icon(
                  LucideIcons.utensilsCrossed,
                  size: 48,
                  color: KimchiColors.inkSoft,
                ),
              ),
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.25),
                  Colors.transparent,
                  Colors.black.withValues(alpha: 0.50),
                ],
              ),
            ),
          ),
          Positioned(
            top: 48,
            left: 16,
            child: _HeroCircle(
              onTap: () => Navigator.of(context).maybePop(),
              child: const Icon(
                LucideIcons.chevronLeft,
                size: 22,
                color: KimchiColors.ink,
              ),
            ),
          ),
          Positioned(
            top: 48,
            right: 16,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.80),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: FavoriteButton(
                  dishId: item.id,
                  variant: FavoriteVariant.ghost,
                ),
              ),
            ),
          ),
          if (!item.available)
            Positioned(
              left: 16,
              bottom: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.90),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  t('client.item.unavailable'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: KimchiColors.ink,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HeroCircle extends StatelessWidget {
  const _HeroCircle({required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.80),
          shape: BoxShape.circle,
        ),
        child: Center(child: child),
      ),
    );
  }
}

/// Badge pilule — fond sand, icone coloree.
class _Badge extends StatelessWidget {
  const _Badge({
    required this.icon,
    required this.iconColor,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: KimchiColors.sand,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: iconColor),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: KimchiColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// Carte restaurant partenaire — avatar, nom, zone, chevron.
class _RestaurantRow extends StatelessWidget {
  const _RestaurantRow({
    required this.restaurant,
    required this.zoneId,
    required this.fromRestaurant,
  });

  final RestaurantModel restaurant;
  final String zoneId;
  final bool fromRestaurant;

  @override
  Widget build(BuildContext context) {
    final logo = restaurant.photos.firstOrNull;
    return PressScale(
      onTap: () {
        if (fromRestaurant) {
          Navigator.of(context).maybePop();
          return;
        }
        Navigator.of(context).pop(restaurant.id);
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: KimchiColors.surface,
          borderRadius: BorderRadius.circular(KimchiRadius.x2l),
          border: Border.all(color: KimchiColors.sandStrong),
          boxShadow: KimchiShadows.card,
        ),
        child: Row(
          children: [
            ClipOval(
              child: SizedBox(
                width: 44,
                height: 44,
                child: logo != null
                    ? Image.asset(logo, fit: BoxFit.cover)
                    : Center(
                        child: Text(
                          restaurant.name.substring(0, 1).toUpperCase(),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: KimchiColors.primary,
                          ),
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    restaurant.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: KimchiColors.ink,
                    ),
                  ),
                  Text(
                    t('client.zones.$zoneId'),
                    style: const TextStyle(
                      fontSize: 12,
                      color: KimchiColors.inkSoft,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              LucideIcons.chevronRight,
              size: 20,
              color: KimchiColors.inkSoft,
            ),
          ],
        ),
      ),
    );
  }
}

/// Barre de commande sticky — total live a gauche, stepper au milieu, CTA a droite.
class _OrderBar extends StatelessWidget {
  const _OrderBar({
    required this.priceXof,
    required this.available,
    required this.qty,
    required this.justAdded,
    required this.onDecrease,
    required this.onIncrease,
    required this.onAdd,
  });

  final int priceXof;
  final bool available;
  final int qty;
  final bool justAdded;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: const BoxDecoration(
        color: KimchiColors.surface,
        border: Border(top: BorderSide(color: KimchiColors.sandStrong)),
      ),
      child: Row(
        children: [
          Text(
            formatXof(priceXof * qty),
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: KimchiColors.ink,
            ),
          ),
          const SizedBox(width: 12),
          // Stepper quantite (1..9).
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(
              color: KimchiColors.sand,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              children: [
                _StepperButton(
                  icon: LucideIcons.minus,
                  onTap: qty <= 1 ? null : onDecrease,
                ),
                SizedBox(
                  width: 20,
                  child: Text(
                    '$qty',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: KimchiColors.ink,
                    ),
                  ),
                ),
                _StepperButton(
                  icon: LucideIcons.plus,
                  onTap: qty >= 9 ? null : onIncrease,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: PressScale(
              onTap: available ? onAdd : () {},
              child: Container(
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: justAdded
                      ? KimchiColors.success
                      : KimchiColors.primary,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: KimchiShadows.card,
                ),
                child: Opacity(
                  opacity: available ? 1 : 0.4,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (justAdded)
                        const Icon(
                          LucideIcons.check,
                          size: 16,
                          color: Colors.white,
                        ),
                      if (justAdded) const SizedBox(width: 6),
                      Text(
                        justAdded
                            ? t('client.item.added')
                            : t('client.item.add'),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: KimchiColors.ivory,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return PressScale(
      onTap: onTap ?? () {},
      child: Opacity(
        opacity: enabled ? 1 : 0.4,
        child: Container(
          width: 32,
          height: 32,
          decoration: const BoxDecoration(shape: BoxShape.circle),
          child: Icon(icon, size: 16, color: KimchiColors.ink),
        ),
      ),
    );
  }
}
