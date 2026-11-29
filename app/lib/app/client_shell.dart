import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../core/theme/kimchi_icons.dart';

import '../core/domain/delivery.dart';
import '../core/i18n/i18n.dart';
import '../core/layout/kimchi_layout.dart';
import 'shell_cubit.dart';
import '../features/cart/presentation/bloc/cart_cubit.dart';
import '../features/checkout/presentation/bloc/delivery_cubit.dart';
import '../injection.dart';
import '../features/onboarding/data/onboarding_storage.dart';
import '../features/onboarding/presentation/bloc/onboarding_cubit.dart';
import '../core/theme/app_theme.dart';
import '../features/cart/presentation/widgets/cart_floater.dart';
import '../features/checkout/presentation/screens/address_map_screen.dart';
import '../features/home/presentation/screens/home_screen.dart';
import '../features/search/presentation/screens/search_screen.dart';
import '../features/orders/presentation/screens/orders_screen.dart';
import '../features/favorites/presentation/screens/favorites_screen.dart';
import '../features/account/presentation/screens/account_screen.dart';
import '../widgets/press_scale.dart';
import 'navigation.dart';

/// App shell client — portage de `client-shell.tsx`, rendu responsive :
/// - compact / medium : header + contenu + dock bas
/// - expanded : rail lateral + contenu centre (desktop / web large)
class ClientShell extends StatefulWidget {
  const ClientShell({super.key, this.shell});

  /// Fourni par `StatefulShellRoute.indexedStack`. Quand il est absent
  /// (tests de layout historiques), le shell retombe sur `ShellCubit` — le
  /// rendu et les 5 onglets restent identiques.
  final StatefulNavigationShell? shell;

  @override
  State<ClientShell> createState() => _ClientShellState();
}

class _ClientShellState extends State<ClientShell> {
  final _navKeys = List<GlobalKey<NavigatorState>>.generate(
    5,
    (_) => GlobalKey<NavigatorState>(),
  );

  static const _tabMeta = [
    (LucideIcons.home, LucideIcons.home, 'client.nav.home'),
    (LucideIcons.search, LucideIcons.search, 'client.nav.search'),
    (LucideIcons.receipt, LucideIcons.receipt, 'client.nav.orders'),
    (LucideIcons.heart, LucideIcons.heart, 'client.nav.favorites'),
    (LucideIcons.user, LucideIcons.user, 'client.nav.profile'),
  ];

  static const _tabHomes = [
    HomeScreen(),
    SearchScreen(),
    OrdersScreen(),
    FavoritesScreen(),
    AccountScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final shellState = context.watch<ShellCubit>();
    final cartState = context.watch<CartCubit>().state;
    final shell = widget.shell;
    final tab = shell?.currentIndex ?? shellState.state;
    final zoneId = sl.isRegistered<OnboardingCubit>()
        ? sl<OnboardingCubit>().state.zoneId
        : OnboardingStorage.defaultZoneId;
    final useRail = KimchiLayout.useNavigationRail(context);
    if (shell != null && shellState.state != tab) {
      // L'onglet affiché vient du routeur ; le Cubit sert seulement aux
      // redirections d'URL courtes et aux tests sans routeur.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) shellState.goToTab(tab);
      });
    }
    void selectTab(int index) {
      if (shell != null) {
        shell.goBranch(index, initialLocation: index == shell.currentIndex);
        shellState.goToTab(index);
      } else {
        shellState.goToTab(index);
      }
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (shell != null) {
          final nav = shell.shellRouteContext.navigatorKey.currentState;
          if (nav != null && nav.canPop()) {
            nav.pop();
            return;
          }
          if (tab != 0) selectTab(0);
          return;
        }
        final nav = _navKeys[tab].currentState;
        if (nav != null && nav.canPop()) {
          nav.pop();
          return;
        }
        if (tab != ShellCubit.tabHome) {
          shellState.goToTab(ShellCubit.tabHome);
        }
      },
      child: Scaffold(
        backgroundColor: KimchiColors.backgroundWarm,
        body: useRail
            ? _WideShell(
                tab: tab,
                cartCount: cartState.itemCount,
                zoneId: zoneId,
                showFloater:
                    cartState.itemCount > 0 && tab != ShellCubit.tabOrders,
                navKeys: _navKeys,
                branchView: shell,
                onSelect: selectTab,
              )
            : _CompactShell(
                tab: tab,
                cartCount: cartState.itemCount,
                zoneId: zoneId,
                showFloater:
                    cartState.itemCount > 0 && tab != ShellCubit.tabOrders,
                navKeys: _navKeys,
                branchView: shell,
                onSelect: selectTab,
              ),
      ),
    );
  }
}

class _CompactShell extends StatelessWidget {
  const _CompactShell({
    required this.tab,
    required this.cartCount,
    required this.zoneId,
    required this.showFloater,
    required this.navKeys,
    required this.onSelect,
    this.branchView,
  });

  final int tab;
  final int cartCount;
  final String zoneId;
  final bool showFloater;
  final List<GlobalKey<NavigatorState>> navKeys;
  final void Function(int) onSelect;
  final Widget? branchView;

  @override
  Widget build(BuildContext context) {
    return KimchiContentFrame(
      backgroundColor: KimchiColors.backgroundWarm,
      child: Scaffold(
        backgroundColor: KimchiColors.backgroundWarm,
        appBar: tab == ShellCubit.tabHome ? HomeHeader(zoneId: zoneId) : null,
        body: Stack(
          children: [
            if (branchView != null)
              Positioned.fill(child: branchView!)
            else
              IndexedStack(
                index: tab,
                children: [
                  for (var i = 0; i < _ClientShellState._tabHomes.length; i++)
                    _TabNavigator(
                      navigatorKey: navKeys[i],
                      home: _ClientShellState._tabHomes[i],
                    ),
                ],
              ),
            if (showFloater)
              const Positioned(
                bottom: 16,
                left: 16,
                right: 16,
                child: CartFloater(),
              ),
          ],
        ),
        // Barre ancrée style Uber Eats : fond surface, fine bordure
        // supérieure, elevation 0, items natifs.
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            color: KimchiColors.surface,
            border: Border(
              top: BorderSide(color: KimchiColors.sandStrong, width: 1.0),
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4.0),
              child: BottomNavigationBar(
                currentIndex: tab,
                onTap: onSelect,
                type: BottomNavigationBarType.fixed,
                backgroundColor: KimchiColors.surface,
                elevation: 0,
                selectedItemColor: KimchiColors.primary,
                unselectedItemColor: KimchiColors.inkSoft,
                selectedFontSize: 11,
                unselectedFontSize: 11,
                selectedLabelStyle: const TextStyle(
                  fontWeight: FontWeight.w600,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontWeight: FontWeight.w500,
                ),
                items: [
                  for (var i = 0; i < _ClientShellState._tabMeta.length; i++)
                    BottomNavigationBarItem(
                      icon: _NavBadge(
                        count: i == ShellCubit.tabOrders ? cartCount : 0,
                        child: Icon(_ClientShellState._tabMeta[i].$1),
                      ),
                      activeIcon: _NavBadge(
                        count: i == ShellCubit.tabOrders ? cartCount : 0,
                        child: Icon(_ClientShellState._tabMeta[i].$2),
                      ),
                      label: t(_ClientShellState._tabMeta[i].$3),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WideShell extends StatelessWidget {
  const _WideShell({
    required this.tab,
    required this.cartCount,
    required this.zoneId,
    required this.showFloater,
    required this.navKeys,
    required this.onSelect,
    this.branchView,
  });

  final int tab;
  final int cartCount;
  final String zoneId;
  final bool showFloater;
  final List<GlobalKey<NavigatorState>> navKeys;
  final void Function(int) onSelect;
  final Widget? branchView;

  @override
  Widget build(BuildContext context) {
    final extended = KimchiLayout.useExtendedRail(context);
    return SafeArea(
      child: Row(
        children: [
          _SideRail(
            tab: tab,
            cartCount: cartCount,
            extended: extended,
            onSelect: onSelect,
          ),
          Expanded(
            child: ColoredBox(
              color: KimchiColors.sand.withValues(alpha: 0.35),
              child: KimchiContentFrame(
                backgroundColor: KimchiColors.backgroundWarm,
                child: Scaffold(
                  backgroundColor: KimchiColors.backgroundWarm,
                  appBar: tab == ShellCubit.tabHome
                      ? HomeHeader(zoneId: zoneId)
                      : null,
                  body: Stack(
                    children: [
                      if (branchView != null)
                        Positioned.fill(child: branchView!)
                      else
                        IndexedStack(
                          index: tab,
                          children: [
                            for (
                              var i = 0;
                              i < _ClientShellState._tabHomes.length;
                              i++
                            )
                              _TabNavigator(
                                navigatorKey: navKeys[i],
                                home: _ClientShellState._tabHomes[i],
                              ),
                          ],
                        ),
                      if (showFloater)
                        const Positioned(
                          left: 24,
                          right: 24,
                          bottom: 24,
                          child: CartFloater(),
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

class _SideRail extends StatelessWidget {
  const _SideRail({
    required this.tab,
    required this.cartCount,
    required this.extended,
    required this.onSelect,
  });

  final int tab;
  final int cartCount;
  final bool extended;
  final void Function(int) onSelect;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: KimchiColors.deep,
      child: SizedBox(
        width: extended
            ? KimchiLayout.railExtendedWidth
            : KimchiLayout.railWidth,
        child: Column(
          children: [
            const SizedBox(height: 20),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: extended ? 20 : 12),
              child: Row(
                mainAxisAlignment: extended
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,
                children: [
                  const Icon(
                    LucideIcons.conciergeBell,
                    color: KimchiColors.ivory,
                    size: 22,
                  ),
                  if (extended) ...[
                    const SizedBox(width: 10),
                    Text(
                      t('common.appName'),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                        color: KimchiColors.ivory,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 28),
            for (var i = 0; i < _ClientShellState._tabMeta.length; i++)
              _RailDestination(
                icon: _ClientShellState._tabMeta[i].$1,
                selectedIcon: _ClientShellState._tabMeta[i].$2,
                labelKey: _ClientShellState._tabMeta[i].$3,
                selected: tab == i,
                extended: extended,
                badgeCount: i == ShellCubit.tabOrders ? cartCount : 0,
                onTap: () => onSelect(i),
              ),
            const Spacer(),
          ],
        ),
      ),
    );
  }
}

class _RailDestination extends StatelessWidget {
  const _RailDestination({
    required this.icon,
    required this.selectedIcon,
    required this.labelKey,
    required this.selected,
    required this.extended,
    required this.badgeCount,
    required this.onTap,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String labelKey;
  final bool selected;
  final bool extended;
  final int badgeCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected
        ? KimchiColors.ivory
        : KimchiColors.ivory.withValues(alpha: 0.55);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: PressScale(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: EdgeInsets.symmetric(
            horizontal: extended ? 14 : 0,
            vertical: 12,
          ),
          decoration: BoxDecoration(
            color: selected
                ? KimchiColors.primary.withValues(alpha: 0.85)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(KimchiRadius.lg),
          ),
          child: Row(
            mainAxisAlignment: extended
                ? MainAxisAlignment.start
                : MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(selected ? selectedIcon : icon, size: 22, color: fg),
                  if (badgeCount > 0)
                    Positioned(
                      top: -6,
                      right: -8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: KimchiColors.accent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          badgeCount > 99 ? '99+' : '$badgeCount',
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: KimchiColors.deep,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              if (extended) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    t(labelKey),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: fg,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TabNavigator extends StatelessWidget {
  const _TabNavigator({required this.navigatorKey, required this.home});

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget home;

  @override
  Widget build(BuildContext context) {
    return Navigator(
      key: navigatorKey,
      onGenerateRoute: (settings) =>
          MaterialPageRoute<void>(settings: settings, builder: (_) => home),
    );
  }
}

/// Cadre responsive — utilise partout (shell, takeover, onboarding).
class MaxWidth430 extends StatelessWidget {
  const MaxWidth430({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return KimchiContentFrame(
      backgroundColor: KimchiColors.backgroundWarm,
      child: child,
    );
  }
}

/// Badge natif de notification sur un item de navigation (onglet Commandes).
class _NavBadge extends StatelessWidget {
  const _NavBadge({required this.count, required this.child});

  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Badge(
      isLabelVisible: count > 0,
      label: Text(count > 99 ? '99+' : '$count'),
      backgroundColor: KimchiColors.primary,
      textColor: KimchiColors.ivory,
      child: child,
    );
  }
}

/// Header dedie a l'Accueil — pilule zone cliquable vers la carte plein
/// écran (`AddressMapScreen`, centrée sur la zone courante) : le repère
/// choisi y alimente le gate livraison. Les autres onglets ont leur
/// propre en-tete dans leur ecran (recherche, grands titres).
class HomeHeader extends StatelessWidget implements PreferredSizeWidget {
  const HomeHeader({super.key, required this.zoneId});

  final String zoneId;

  Future<void> _openMap(BuildContext context) async {
    final delivery = context.read<DeliveryCubit>();
    final cart = context.read<CartCubit>();
    final result = await pushTakeover<(ZonePoint, String)>(
      context,
      AddressMapScreen(
        initialPin: delivery.state.pin,
        landmark: delivery.state.landmark,
      ),
    );
    if (result != null && context.mounted) {
      delivery.confirmDeliveryLocation(
        lat: result.$1.lat,
        lng: result.$1.lng,
        landmark: result.$2,
        restaurantIds: cart.state.restaurantIds,
      );
    }
  }

  @override
  Size get preferredSize => const Size.fromHeight(66);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: KimchiColors.surface,
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(KimchiRadius.x2l),
        ),
        border: Border.all(color: KimchiColors.sandStrong, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF24121F).withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: const Color(0xFF24121F).withValues(alpha: 0.03),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(KimchiRadius.x2l),
        ),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: SafeArea(
            bottom: false,
            child: Container(
              height: 66,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: PressScale(
                      onTap: () => _openMap(context),
                      child: Container(
                        height: 42,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFDF7F2),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: const Color(0xFFE8DFD8),
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(
                                0xFF24121F,
                              ).withValues(alpha: 0.05),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              LucideIcons.mapPin,
                              size: 16,
                              color: KimchiColors.primary,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                t('client.zone', {
                                  'zone': t('client.zones.$zoneId'),
                                }),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: KimchiColors.ink,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              LucideIcons.chevronRight,
                              size: 16,
                              color: KimchiColors.inkSoft,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
