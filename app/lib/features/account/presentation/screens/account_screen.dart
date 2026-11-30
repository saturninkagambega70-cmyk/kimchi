import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/kimchi_icons.dart';

import '../../../../app/detail_pages.dart';
import '../../../../app/item_routes.dart';
import '../../../../app/navigation.dart';
import '../../../../app/shell_cubit.dart';
import '../../../../core/data/catalog.dart';
import '../../../../core/domain/phone.dart';
import '../../../../core/i18n/i18n.dart';
import '../../../../core/layout/kimchi_layout.dart';
import '../../../../core/models/models.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/money.dart';
import '../../../catalog/presentation/bloc/catalog_bloc.dart';
import '../../../catalog/presentation/bloc/catalog_state.dart';
import '../../../catalog/presentation/catalog_ui.dart';
import '../../../../widgets/press_scale.dart';
import '../../../auth/domain/entities/auth_session.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../favorites/presentation/bloc/favorites_bloc.dart';
import '../../../orders/presentation/widgets/order_views.dart';
import '../../../orders/domain/entities/order.dart';
import '../../../orders/presentation/bloc/orders_bloc.dart';
import '../../../orders/presentation/order_view_adapters.dart';
import 'help_screen.dart';
import 'partner_signup_screen.dart';
import '../bloc/account_bloc.dart';
import '../bloc/account_event.dart';
import 'addresses_screen.dart';
import '../../../../core/i18n/locale_cubit.dart';
import '../../../../core/utils/dates.dart';

/// Compte/Profil — portage de `account/page.tsx` : identite, favoris, historique,
/// adresses, paiement, langue, reglages. Invite d'abord (BR-09).
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final accountState = context.watch<AccountBloc>().state;
    final favorites = context.watch<FavoritesBloc>().state;
    final ordersState = context.watch<OrdersBloc>().state;
    final authState = context.watch<AuthBloc>().state;
    final shell = context.watch<ShellCubit>();
    final locale = context.watch<LocaleCubit>().state;

    // AuthBloc fait foi pour la session (invité, rôle, logout). AccountBloc
    // fournit uniquement le nom saisi localement et les adresses scopées.
    final authUser = authState.user;
    final isGuest = authUser == null;
    void goTab(int index) {
      if (shell.state != index) openTab(context, index);
    }

    var catalog = const CatalogState();
    try {
      catalog = context.watch<CatalogBloc>().state;
    } catch (_) {
      // Tests/widgets historiques sans CatalogBloc : fallback catalogue legacy.
    }
    final restaurantsById = <String, RestaurantModel>{
      for (final r in restaurantsToUi(
        catalog.restaurants,
        zones: catalog.zones,
      ))
        r.id: r,
      for (final r in Catalog.restaurants) r.id: r,
    };
    final dishesById = <String, MenuItemModel>{
      for (final item in catalog.items.map(itemToUi)) item.id: item,
      for (final item in Catalog.items) item.id: item,
    };
    final favoriteRestaurants = favorites.restaurantIds
        .map((id) => restaurantsById[id])
        .whereType<RestaurantModel>()
        .toList();
    final favoriteDishes = favorites.dishIds
        .map((id) => dishesById[id])
        .whereType<MenuItemModel>()
        .toList();
    final favCount = favoriteRestaurants.length + favoriteDishes.length;
    final recentOrders = ordersState.orders.take(3).toList();
    // Adresses enregistrées d'abord ; à défaut, repères réels des commandes.
    final storedLandmarks = accountState.addresses
        .map((address) => address.line.trim())
        .where((line) => line.isNotEmpty);
    final orderLandmarks = ordersState.orders
        .map((order) => order.address)
        .whereType<String>()
        .where((line) => line.trim().isNotEmpty)
        .map((line) => line.trim());
    final landmarks =
        (storedLandmarks.isNotEmpty ? storedLandmarks : orderLandmarks)
            .toSet()
            .toList();
    final lastPaymentKey =
        ordersState.orders.firstOrNull?.paymentMethod.labelKey;
    final previewRestaurants = favoriteRestaurants.take(2).toList();
    final dishSlots = 2 - previewRestaurants.length;
    final previewDishes = dishSlots > 0
        ? favoriteDishes.take(dishSlots).toList()
        : const <MenuItemModel>[];

    // SafeArea haute : sans AppBar globale sur cet onglet, le contenu ne
    // doit pas remonter sous la barre d'etat du telephone.
    return SafeArea(
      top: true,
      bottom: false,
      child: SingleChildScrollView(
        padding: KimchiLayout.pagePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    t('account.title'),
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: KimchiColors.ink,
                    ),
                  ),
                ),
                PressScale(
                  onTap: () => pushInShell(context, const HelpScreen()),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: KimchiColors.surface,
                      shape: BoxShape.circle,
                      border: Border.all(color: KimchiColors.sandStrong),
                      boxShadow: KimchiShadows.card,
                    ),
                    child: const Icon(
                      LucideIcons.helpCircle,
                      size: 20,
                      color: KimchiColors.ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (isGuest)
              const _GuestCard()
            else
              _ProfileCard(
                user: authUser,
                displayName: accountState.displayName,
              ),
            // F7 : une panne de chargement du profil/adresses ne doit pas être
            // masquée par les états vides. Bandeau compact + retry explicite,
            // same vocabulaire visuel que le bandeau Favoris.
            if (accountState.failure != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: _AccountErrorBanner(
                  onRetry: () => context.read<AccountBloc>().retry(authUser),
                ),
              ),
            const SizedBox(height: 24),
            _SectionHeader(
              title: t('account.favorites'),
              action: t('account.seeAll'),
              onAction: () => goTab(ShellCubit.tabFavorites),
            ),
            const SizedBox(height: 12),
            if (favCount == 0)
              _HintCard(
                icon: LucideIcons.heart,
                title: t('account.emptyFavorites'),
                hint: t('account.emptyFavoritesHint'),
                action: t('account.explore'),
                onAction: () => goTab(ShellCubit.tabHome),
              )
            else ...[
              for (final restaurant in previewRestaurants)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _SimpleRow(
                    title: restaurant.name,
                    photo: restaurant.photos.firstOrNull,
                    onTap: () =>
                        pushInShell(context, restaurantPage(restaurant.id)),
                  ),
                ),
              for (final dish in previewDishes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _SimpleRow(
                    title: dish.name,
                    subtitle: Catalog.restaurantById(dish.restaurantId)?.name,
                    onTap: () => openItemPage(context, dish.id),
                  ),
                ),
            ],
            const SizedBox(height: 24),
            _SectionHeader(
              title: t('account.history'),
              action: t('account.seeAll'),
              onAction: () => goTab(ShellCubit.tabOrders),
            ),
            const SizedBox(height: 12),
            if (recentOrders.isEmpty)
              _InlineHint(
                icon: LucideIcons.history,
                title: t('account.emptyHistory'),
                hint: t('account.emptyHistoryHint'),
                action: t('account.explore'),
                onAction: () => goTab(ShellCubit.tabHome),
              )
            else
              for (final order in recentOrders)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: PressScale(
                    onTap: () =>
                        pushInShell(context, orderDetailPage(order.id)),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: KimchiColors.surface,
                        borderRadius: BorderRadius.circular(KimchiRadius.x2l),
                        border: Border.all(color: KimchiColors.sandStrong),
                        boxShadow: KimchiShadows.card,
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  order.restaurantName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: KimchiColors.ink,
                                  ),
                                ),
                              ),
                              Text(
                                formatXof(order.totalXof),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: KimchiColors.primary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  formatMonthDay(order.placedAt),
                                  style: KimchiTheme.caption,
                                ),
                              ),
                              OrderStatusBadge(
                                status: order.status.legacyStatus,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            const SizedBox(height: 24),
            Text(t('account.addresses'), style: KimchiTheme.h3),
            const SizedBox(height: 12),
            if (accountState.isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: CircularProgressIndicator(color: KimchiColors.primary),
                ),
              )
            else if (landmarks.isEmpty)
              _InlineHint(
                icon: LucideIcons.mapPin,
                title: t('account.emptyAddresses'),
                hint: t('account.emptyAddressesHint'),
                action: t('account.addressesAdd'),
                onAction: () => pushInShell(context, const AddressesScreen()),
              )
            else
              for (final landmark in landmarks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _SimpleRow(title: landmark, icon: LucideIcons.mapPin),
                ),
            // Lien discret vers le CRUD d'adresses (même style que les
            // lignes de réglage, aucune nouvelle couleur).
            _LinkTile(
              icon: LucideIcons.plus,
              label: t('account.addressesAdd'),
              onTap: () => pushInShell(context, const AddressesScreen()),
            ),
            const SizedBox(height: 24),
            // Préférences (paiement, langue) — carte groupée secondaire SANS
            // ombre : l'élévation marque la différence avec les cartes de
            // contenu (favoris, commandes) qui gardent KimchiShadows.card.
            Container(
              decoration: BoxDecoration(
                color: KimchiColors.surface,
                borderRadius: BorderRadius.circular(KimchiRadius.x2l),
                border: Border.all(color: KimchiColors.sandStrong),
              ),
              child: Column(
                children: [
                  _ValueTile(
                    icon: LucideIcons.smartphone,
                    label: t('account.payment'),
                    // Dernier moyen réellement utilisé : aucune valeur simulée.
                    value: lastPaymentKey == null
                        ? t('account.noPaymentYet')
                        : t(lastPaymentKey),
                    subValue: lastPaymentKey == null
                        ? null
                        : t('account.lastProviderUsed'),
                  ),
                  const Divider(height: 1, color: KimchiColors.sand),
                  _ValueTile(
                    icon: LucideIcons.languages,
                    label: t('account.language'),
                    value: _languageLabel(locale),
                    onTap: () => _showLanguagePicker(context),
                  ),
                ],
              ),
            ),
            if (isGuest) ...[
              const SizedBox(height: 16),
              PressScale(
                onTap: () => openLogin(context, from: '/account'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        LucideIcons.logIn,
                        size: 20,
                        color: KimchiColors.primary,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        t('account.signIn'),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: KimchiColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ] else ...[
              const SizedBox(height: 16),
              // Déconnexion — ligne plate sur ivoire (pas de carte) :
              // action secondaire, l'icône rouge reste le seul repère.
              PressScale(
                onTap: () =>
                    context.read<AccountBloc>().add(const AccountSignedOut()),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        LucideIcons.logOut,
                        size: 20,
                        color: KimchiColors.primary,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        t('account.signOut'),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: KimchiColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
            Text(
              t('account.settingsSupport').toUpperCase(),
              style: KimchiTheme.caption.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: KimchiColors.surface,
                borderRadius: BorderRadius.circular(KimchiRadius.x2l),
                border: Border.all(color: KimchiColors.sandStrong),
              ),
              child: Column(
                children: [
                  _LinkTile(
                    icon: LucideIcons.helpCircle,
                    label: t('account.help'),
                    onTap: () => pushInShell(context, const HelpScreen()),
                  ),
                  const Divider(height: 1, color: KimchiColors.sand),
                  _LinkTile(
                    icon: LucideIcons.store,
                    label: t('account.partnerCta'),
                    onTap: () =>
                        pushInShell(context, const PartnerSignupScreen()),
                  ),
                  if (authUser?.role == AuthRole.restaurant) ...[
                    const Divider(height: 1, color: KimchiColors.sand),
                    _LinkTile(
                      icon: LucideIcons.store,
                      label: t('restaurant.pro.space'),
                      onTap: () => context.go('/restaurant-space'),
                    ),
                  ],
                  if (authUser?.role == AuthRole.admin) ...[
                    const Divider(height: 1, color: KimchiColors.sand),
                    _LinkTile(
                      icon: LucideIcons.shieldCheck,
                      label: t('common.dashboard'),
                      onTap: () => context.go('/admin'),
                    ),
                  ],
                  const Divider(height: 1, color: KimchiColors.sand),
                  _LinkTile(
                    icon: LucideIcons.fileText,
                    label: t('account.legal'),
                    onTap: () => pushInShell(context, const LegalScreen()),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text(
              t('account.appFooter'),
              textAlign: TextAlign.center,
              style: KimchiTheme.caption,
            ),
          ],
        ),
      ),
    );
  }

  static String _languageLabel(Locale locale) => switch (locale.languageCode) {
    'en' => t('account.languageEnglish'),
    _ => t('account.languageFrench'),
  };

  /// Selecteur FR/EN — la preference est persistee par LocaleCubit et
  /// MaterialApp reconstruit tout l'arbre avec la nouvelle langue.
  static Future<void> _showLanguagePicker(BuildContext context) async {
    final cubit = context.read<LocaleCubit>();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: KimchiColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(KimchiRadius.x3l),
        ),
      ),
      builder: (sheetContext) {
        final current = context.read<LocaleCubit>().state;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(t('account.languagePickerTitle'), style: KimchiTheme.h3),
                const SizedBox(height: 4),
                Text(
                  t('account.languagePickerHint'),
                  style: KimchiTheme.caption,
                ),
                const SizedBox(height: 14),
                _LanguageOption(
                  label: t('account.languageFrench'),
                  selected: current.languageCode == 'fr',
                  onTap: () {
                    cubit.setLocale(const Locale('fr'));
                    Navigator.of(sheetContext).pop();
                  },
                ),
                const SizedBox(height: 8),
                _LanguageOption(
                  label: t('account.languageEnglish'),
                  selected: current.languageCode == 'en',
                  onTap: () {
                    cubit.setLocale(const Locale('en'));
                    Navigator.of(sheetContext).pop();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _LanguageOption extends StatelessWidget {
  const _LanguageOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: selected
              ? KimchiColors.sand.withValues(alpha: 0.45)
              : KimchiColors.ivory,
          borderRadius: BorderRadius.circular(KimchiRadius.lg),
          border: Border.all(
            color: selected ? KimchiColors.primary : KimchiColors.sandStrong,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: KimchiColors.ink,
                ),
              ),
            ),
            if (selected)
              const Icon(
                LucideIcons.check,
                size: 18,
                color: KimchiColors.primary,
              ),
          ],
        ),
      ),
    );
  }
}

class _GuestCard extends StatelessWidget {
  const _GuestCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: KimchiColors.surface,
        borderRadius: BorderRadius.circular(KimchiRadius.xl),
        border: Border.all(color: KimchiColors.sandStrong),
        boxShadow: KimchiShadows.card,
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: KimchiColors.sand.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(KimchiRadius.lg),
            ),
            child: const Icon(
              LucideIcons.user,
              size: 22,
              color: KimchiColors.primary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              t('account.guestBannerHint'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: KimchiTheme.body.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: KimchiColors.ink,
              ),
            ),
          ),
          const SizedBox(width: 10),
          PressScale(
            onTap: () => openLogin(context, from: '/account'),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              decoration: BoxDecoration(
                color: KimchiColors.primary,
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(
                    color: KimchiColors.primary.withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                t('account.signIn'),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: KimchiColors.ivory,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileCard extends StatefulWidget {
  const _ProfileCard({required this.user, required this.displayName});

  final AuthUser? user;
  final String? displayName;

  @override
  State<_ProfileCard> createState() => _ProfileCardState();
}

class _ProfileCardState extends State<_ProfileCard> {
  bool _editing = false;
  late final TextEditingController _name;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.displayName ?? '');
  }

  @override
  void didUpdateWidget(covariant _ProfileCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_editing && widget.displayName != oldWidget.displayName) {
      _name.text = widget.displayName ?? '';
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final phone = widget.user?.phone;
    final masked = phone == null ? null : maskPhone(phone);
    final digits = (masked ?? 'R').replaceAll(RegExp(r'\D'), '');
    final initials = digits.length >= 2
        ? digits.substring(digits.length - 2)
        : (digits.isEmpty ? 'R' : digits);
    final name = widget.displayName ?? widget.user?.name ?? t('account.hello');

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: KimchiColors.deep,
        borderRadius: BorderRadius.circular(KimchiRadius.x3l),
        boxShadow: KimchiShadows.lift,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: KimchiColors.ivory.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    initials,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: KimchiColors.accent,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: KimchiColors.ivory,
                      ),
                    ),
                    Text(
                      masked ?? t('account.phoneUnverified'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: KimchiColors.ivory.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          PressScale(
            onTap: () => setState(() => _editing = !_editing),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: KimchiColors.ivory.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    LucideIcons.pencil,
                    size: 14,
                    color: KimchiColors.ivory,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    t('account.editName'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: KimchiColors.ivory,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_editing) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _name,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: KimchiColors.ivory,
                    ),
                    decoration: InputDecoration(
                      hintText: t('account.nameLabel'),
                      hintStyle: TextStyle(
                        color: KimchiColors.ivory.withValues(alpha: 0.50),
                      ),
                      filled: true,
                      fillColor: KimchiColors.ivory.withValues(alpha: 0.10),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(KimchiRadius.lg),
                        borderSide: BorderSide(
                          color: KimchiColors.ivory.withValues(alpha: 0.20),
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(KimchiRadius.lg),
                        borderSide: const BorderSide(
                          color: KimchiColors.accent,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                PressScale(
                  onTap: () {
                    context.read<AccountBloc>().add(
                      AccountNameChanged(_name.text),
                    );
                    setState(() => _editing = false);
                  },
                  child: Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: KimchiColors.ivory,
                      borderRadius: BorderRadius.circular(KimchiRadius.lg),
                    ),
                    child: Text(
                      t('account.save'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: KimchiColors.ink,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.action,
    required this.onAction,
  });

  final String title;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(title, style: KimchiTheme.h3)),
        PressScale(
          onTap: onAction,
          child: Row(
            children: [
              Text(
                action,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: KimchiColors.primary,
                ),
              ),
              const Icon(
                LucideIcons.chevronRight,
                size: 16,
                color: KimchiColors.primary,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HintCard extends StatelessWidget {
  const _HintCard({
    required this.icon,
    required this.title,
    required this.hint,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String hint;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: KimchiColors.surface,
        borderRadius: BorderRadius.circular(KimchiRadius.x2l),
        border: Border.all(color: KimchiColors.sandStrong),
        boxShadow: KimchiShadows.card,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: KimchiColors.sand,
              borderRadius: BorderRadius.circular(KimchiRadius.x2l),
            ),
            child: Icon(icon, size: 20, color: KimchiColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: KimchiColors.ink,
                  ),
                ),
                Text(
                  hint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: KimchiColors.inkSoft,
                  ),
                ),
              ],
            ),
          ),
          if (action != null && onAction != null)
            PressScale(
              onTap: onAction!,
              child: Text(
                action!,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: KimchiColors.primary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SimpleRow extends StatelessWidget {
  const _SimpleRow({
    required this.title,
    this.subtitle,
    this.icon,
    this.photo,
    this.onTap,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final String? photo;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: KimchiColors.surface,
        borderRadius: BorderRadius.circular(KimchiRadius.x2l),
        border: Border.all(color: KimchiColors.sandStrong),
        boxShadow: KimchiShadows.card,
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(KimchiRadius.lg),
            child: SizedBox(
              width: 48,
              height: 48,
              child: photo != null
                  ? Image.asset(photo!, fit: BoxFit.cover)
                  : ColoredBox(
                      color: KimchiColors.sand,
                      child: Icon(
                        icon ?? LucideIcons.heart,
                        size: 18,
                        color: KimchiColors.primary,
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
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: KimchiColors.ink,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: KimchiColors.inkSoft,
                    ),
                  ),
              ],
            ),
          ),
          if (onTap != null)
            const Icon(
              LucideIcons.chevronRight,
              size: 16,
              color: KimchiColors.inkSoft,
            ),
        ],
      ),
    );
    if (onTap == null) return row;
    return PressScale(onTap: onTap!, child: row);
  }
}

class _LinkTile extends StatelessWidget {
  const _LinkTile({required this.icon, required this.label, this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap ?? () {},
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 20, color: KimchiColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: KimchiColors.ink,
                ),
              ),
            ),
            const Icon(
              LucideIcons.chevronRight,
              size: 16,
              color: KimchiColors.inkSoft,
            ),
          ],
        ),
      ),
    );
  }
}

/// Ligne de préférence (paiement, langue) — icône plate sans cercle, pas de
/// chevron (non navigable) : label à gauche, valeur à droite. Poids visuel
/// secondaire assumé, à distinguer des entrées de contenu (_SimpleRow).
class _ValueTile extends StatelessWidget {
  const _ValueTile({
    required this.icon,
    required this.label,
    required this.value,
    this.subValue,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? subValue;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Icon(icon, size: 20, color: KimchiColors.inkSoft),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: KimchiColors.ink,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  value,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: KimchiColors.inkSoft,
                  ),
                ),
                if (subValue != null)
                  Text(
                    subValue!,
                    textAlign: TextAlign.right,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: KimchiColors.inkSoft,
                    ),
                  ),
              ],
            ),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 6),
            const Icon(
              LucideIcons.chevronRight,
              size: 16,
              color: KimchiColors.inkSoft,
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return content;
    return PressScale(onTap: onTap!, child: content);
  }
}

/// Empty state compact — une ligne sans carte ni cercle (contraste voulu
/// avec le _HintCard riche réservé aux sections principales) : icône
/// plate, message, action facultative à droite.
class _InlineHint extends StatelessWidget {
  const _InlineHint({
    required this.icon,
    required this.title,
    this.hint,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? hint;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
      child: Row(
        children: [
          Icon(icon, size: 18, color: KimchiColors.inkSoft),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: KimchiColors.ink,
                  ),
                ),
                if (hint != null)
                  Text(
                    hint!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: KimchiColors.inkSoft,
                    ),
                  ),
              ],
            ),
          ),
          if (action != null && onAction != null)
            PressScale(
              onTap: onAction!,
              child: Text(
                action!,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: KimchiColors.primary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Bandeau erreur + retry du profil (F7) — mêmes couleurs et même vocabulaire
/// que le bandeau d'erreur Favoris, aucun nouveau token visuel.
class _AccountErrorBanner extends StatelessWidget {
  const _AccountErrorBanner({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: KimchiColors.surface,
        borderRadius: BorderRadius.circular(KimchiRadius.x2l),
        border: Border.all(color: KimchiColors.sandStrong),
      ),
      child: Row(
        children: [
          const Icon(
            LucideIcons.alertCircle,
            size: 20,
            color: KimchiColors.primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(t('auth.errors.server'), style: KimchiTheme.caption),
          ),
          PressScale(
            onTap: onRetry,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Text(
                t('auth.retry'),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: KimchiColors.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
