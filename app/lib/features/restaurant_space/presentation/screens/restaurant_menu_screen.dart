import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/errors.dart';
import '../../../../core/i18n/i18n.dart';
import '../../../../core/layout/kimchi_layout.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/kimchi_icons.dart';
import '../../../../core/utils/money.dart';
import '../../../../widgets/empty_state.dart';
import '../../../../widgets/press_scale.dart';
import '../../domain/entities/restaurant_menu.dart';
import '../bloc/restaurant_menu_bloc.dart';

/// Dashboard marchand du menu : catégories et plats du restaurant attaché au
/// compte. Le `restaurantId` vient du JWT (jamais d'un champ éditable), donc
/// l'API garantit l'isolation entre restaurants (404 sur autrui).
class RestaurantMenuScreen extends StatefulWidget {
  const RestaurantMenuScreen({super.key, required this.restaurantId});

  final String restaurantId;

  @override
  State<RestaurantMenuScreen> createState() => _RestaurantMenuScreenState();
}

class _RestaurantMenuScreenState extends State<RestaurantMenuScreen> {
  String? _selectedCategoryId;

  @override
  void initState() {
    super.initState();
    context.read<RestaurantMenuBloc>().add(
      RestaurantMenuStarted(widget.restaurantId),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<RestaurantMenuBloc, RestaurantMenuState>(
      listenWhen: (previous, current) =>
          current.failure != null && current.failure != previous.failure,
      listener: (context, state) {
        final messenger = ScaffoldMessenger.maybeOf(context);
        if (messenger != null) {
          messenger
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(_message(state.failure!))));
        }
      },
      child: Scaffold(
        backgroundColor: KimchiColors.ivory,
        appBar: AppBar(
          backgroundColor: KimchiColors.ivory,
          elevation: 0,
          leading: Padding(
            padding: const EdgeInsets.only(left: 12),
            child: PressScale(
              onTap: () => Navigator.of(context).maybePop(),
              child: Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: KimchiColors.surface,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  LucideIcons.arrowLeft,
                  size: 20,
                  color: KimchiColors.ink,
                ),
              ),
            ),
          ),
          title: Text(t('restaurant.menu.title'), style: KimchiTheme.h2),
          actions: [
            PressScale(
              onTap: () => context.read<RestaurantMenuBloc>().add(
                const RestaurantMenuRefreshed(),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  t('admin.overview.refresh'),
                  style: KimchiTheme.caption.copyWith(
                    color: KimchiColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: BlocBuilder<RestaurantMenuBloc, RestaurantMenuState>(
            builder: (context, state) {
              final initialLoading =
                  state.status == RestaurantMenuStatus.initial ||
                  (state.status == RestaurantMenuStatus.loading &&
                      state.items.isEmpty &&
                      state.categories.isEmpty);
              if (initialLoading) {
                return const Center(
                  child: CircularProgressIndicator(color: KimchiColors.primary),
                );
              }
              if (state.status == RestaurantMenuStatus.failure &&
                  state.items.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_message(state.failure), style: KimchiTheme.caption),
                      const SizedBox(height: 12),
                      _ActionButton(
                        label: t('auth.retry'),
                        onTap: () => context.read<RestaurantMenuBloc>().add(
                          const RestaurantMenuRefreshed(),
                        ),
                      ),
                    ],
                  ),
                );
              }
              return _content(context, state);
            },
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, RestaurantMenuState state) {
    final visible = _selectedCategoryId == null
        ? state.items
        : state.items
              .where((item) => item.categoryId == _selectedCategoryId)
              .toList(growable: false);
    return Padding(
      padding: KimchiLayout.pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t('restaurant.menu.description'), style: KimchiTheme.caption),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _ActionButton(
                  label: t('restaurant.menu.addCategory'),
                  onTap: state.pending ? () {} : _showCategoryDialog,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ActionButton(
                  label: t('restaurant.menu.addItem'),
                  onTap: state.pending || state.categories.isEmpty
                      ? () {}
                      : () => _showItemEditor(context, state, null),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (state.categories.isNotEmpty)
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _CategoryChip(
                    label: t('restaurant.menu.allCategories'),
                    selected: _selectedCategoryId == null,
                    onTap: () => setState(() => _selectedCategoryId = null),
                  ),
                  for (final category in state.categories)
                    _CategoryChip(
                      label: category.name,
                      selected: _selectedCategoryId == category.id,
                      onTap: () =>
                          setState(() => _selectedCategoryId = category.id),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          Expanded(
            child: visible.isEmpty
                ? EmptyState(
                    icon: LucideIcons.utensilsCrossed,
                    title: t('restaurant.menu.empty.title'),
                    hint: t('restaurant.menu.empty.warning'),
                  )
                : ListView.separated(
                    itemCount: visible.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) =>
                        _ItemCard(item: visible[index]),
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _showCategoryDialog() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KimchiColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KimchiRadius.x2l),
        ),
        title: Text(
          t('restaurant.menu.categoryDialog.title'),
          style: KimchiTheme.h3,
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 120,
          style: KimchiTheme.body,
          decoration: InputDecoration(
            labelText: t('restaurant.menu.categoryDialog.name'),
            filled: true,
            fillColor: KimchiColors.sand,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(KimchiRadius.lg),
              borderSide: const BorderSide(color: KimchiColors.sandStrong),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              t('restaurant.menu.categoryDialog.cancel'),
              style: KimchiTheme.caption,
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: Text(
              t('restaurant.menu.categoryDialog.create'),
              style: KimchiTheme.caption.copyWith(
                color: KimchiColors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result != null && result.isNotEmpty && mounted) {
      context.read<RestaurantMenuBloc>().add(MenuCategoryCreated(result));
    }
  }

  Future<void> _showItemEditor(
    BuildContext context,
    RestaurantMenuState state,
    MenuItem? item,
  ) async {
    final name = TextEditingController(text: item?.name ?? '');
    final price = TextEditingController(
      text: item == null ? '' : '${item.priceXof}',
    );
    final description = TextEditingController(text: item?.description ?? '');
    final photo = TextEditingController(text: item?.photo ?? '');
    var categoryId = item?.categoryId ?? state.categories.firstOrNull?.id;
    final bloc = context.read<RestaurantMenuBloc>();
    final messenger = ScaffoldMessenger.maybeOf(context);
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: KimchiColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(KimchiRadius.x2l),
          ),
          title: Text(
            item == null
                ? t('restaurant.menu.editor.addTitle')
                : t('restaurant.menu.editor.editTitle'),
            style: KimchiTheme.h3,
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _dialogField(
                  controller: name,
                  label: t('restaurant.menu.editor.name'),
                ),
                const SizedBox(height: 10),
                _dialogField(
                  controller: price,
                  label: t('restaurant.menu.editor.price'),
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: categoryId,
                  decoration: InputDecoration(
                    labelText: t('restaurant.menu.editor.category'),
                    filled: true,
                    fillColor: KimchiColors.sand,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(KimchiRadius.lg),
                    ),
                  ),
                  items: [
                    for (final category in state.categories)
                      DropdownMenuItem<String>(
                        value: category.id,
                        child: Text(category.name),
                      ),
                  ],
                  onChanged: (value) =>
                      setDialogState(() => categoryId = value),
                ),
                const SizedBox(height: 10),
                _dialogField(
                  controller: description,
                  label: t('restaurant.menu.editor.description'),
                ),
                const SizedBox(height: 10),
                _dialogField(
                  controller: photo,
                  label: t('restaurant.menu.editor.photo'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(
                t('restaurant.menu.editor.cancel'),
                style: KimchiTheme.caption,
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(
                t('restaurant.menu.editor.save'),
                style: KimchiTheme.caption.copyWith(
                  color: KimchiColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (result != true || !mounted) {
      name.dispose();
      price.dispose();
      description.dispose();
      photo.dispose();
      return;
    }
    final trimmedName = name.text.trim();
    final priceXof = int.tryParse(price.text.trim());
    void invalid(String message) {
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }

    if (trimmedName.isEmpty) {
      invalid(t('restaurant.menu.errors.nameRequired'));
    } else if (priceXof == null || priceXof <= 0) {
      invalid(t('restaurant.menu.errors.priceInvalid'));
    } else if (categoryId == null || categoryId!.isEmpty) {
      invalid(t('restaurant.menu.errors.categoryInvalid'));
    } else if (item == null) {
      bloc.add(
        MenuItemCreated(
          MenuItemInput(
            categoryId: categoryId!,
            name: trimmedName,
            priceXof: priceXof,
            description: description.text.trim(),
            photo: photo.text.trim(),
            available: true,
          ),
        ),
      );
    } else {
      bloc.add(
        MenuItemUpdated(item.id, <String, dynamic>{
          'name': trimmedName,
          'priceXof': priceXof,
          'categoryId': categoryId!,
          'description': description.text.trim(),
          'photo': photo.text.trim(),
        }),
      );
    }
    name.dispose();
    price.dispose();
    description.dispose();
    photo.dispose();
  }

  Widget _dialogField({
    required TextEditingController controller,
    required String label,
    TextInputType keyboardType = TextInputType.text,
  }) => TextField(
    controller: controller,
    keyboardType: keyboardType,
    style: KimchiTheme.body,
    decoration: InputDecoration(
      labelText: label,
      filled: true,
      fillColor: KimchiColors.sand,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(KimchiRadius.lg),
      ),
    ),
  );

  /// L'éditeur et la confirmation ont besoin de l'état courant des catégories :
  /// les cartes délèguent donc à l'écran qui possède ce state.
  Future<void> _editItem(MenuItem item) async {
    final state = context.read<RestaurantMenuBloc>().state;
    await _showItemEditor(context, state, item);
  }

  Future<void> _deleteItem(MenuItem item) => _confirmDelete(context, item);

  Future<void> _confirmDelete(BuildContext context, MenuItem item) async {
    final bloc = context.read<RestaurantMenuBloc>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KimchiColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KimchiRadius.x2l),
        ),
        title: Text(
          t('restaurant.menu.deleteDialog.title'),
          style: KimchiTheme.h3,
        ),
        content: Text(
          t('restaurant.menu.deleteDialog.description'),
          style: KimchiTheme.body,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              t('restaurant.menu.deleteDialog.cancel'),
              style: KimchiTheme.caption,
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              t('restaurant.menu.deleteDialog.confirm'),
              style: KimchiTheme.caption.copyWith(color: KimchiColors.primary),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      bloc.add(MenuItemDeleted(item.id));
    }
  }

  String _message(Failure? failure) {
    if (failure == null) return t('restaurant.menu.errors.notFound');
    if (failure is ServerFailure && failure.statusCode == 404) {
      return t('restaurant.menu.errors.notFound');
    }
    if (failure is ServerFailure && failure.statusCode == 409) {
      return t('restaurant.menu.errors.categoryNotEmpty');
    }
    if (failure.message.isNotEmpty &&
        !failure.message.contains('_') &&
        failure.code != 'restaurant_id_missing') {
      return failure.message;
    }
    return t('auth.errors.server');
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PressScale(
    onTap: onTap,
    child: Container(
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: KimchiColors.surface,
        borderRadius: BorderRadius.circular(KimchiRadius.lg),
        border: Border.all(color: KimchiColors.sandStrong),
      ),
      child: Text(
        label,
        style: KimchiTheme.caption.copyWith(
          color: KimchiColors.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: PressScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? KimchiColors.primary : KimchiColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: KimchiColors.sandStrong),
        ),
        child: Text(
          label,
          style: KimchiTheme.caption.copyWith(
            color: selected ? KimchiColors.ivory : KimchiColors.ink,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ),
  );
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({required this.item});

  final MenuItem item;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<RestaurantMenuBloc>();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: KimchiColors.surface,
        borderRadius: BorderRadius.circular(KimchiRadius.x2l),
        border: Border.all(color: KimchiColors.sandStrong),
        boxShadow: KimchiShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(item.name, style: KimchiTheme.cardTitle)),
              Text(formatXof(item.priceXof), style: KimchiTheme.price),
            ],
          ),
          if (item.description != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(item.description!, style: KimchiTheme.caption),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              PressScale(
                onTap: () => bloc.add(
                  MenuItemUpdated(item.id, {'available': !item.available}),
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: item.available
                        ? KimchiColors.sand
                        : KimchiColors.surface,
                    borderRadius: BorderRadius.circular(KimchiRadius.lg),
                    border: Border.all(color: KimchiColors.sandStrong),
                  ),
                  child: Text(
                    item.available
                        ? t('restaurant.menu.item.available')
                        : t('restaurant.menu.item.unavailable'),
                    style: KimchiTheme.caption.copyWith(
                      color: KimchiColors.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const Spacer(),
              PressScale(
                onTap: () => _showEditor(context),
                child: const Padding(
                  padding: EdgeInsets.all(8),
                  child: Icon(
                    LucideIcons.pencil,
                    size: 18,
                    color: KimchiColors.inkSoft,
                  ),
                ),
              ),
              PressScale(
                onTap: () => _confirmDeleteFor(context),
                child: const Padding(
                  padding: EdgeInsets.all(8),
                  child: Icon(
                    LucideIcons.trash2,
                    size: 18,
                    color: KimchiColors.inkSoft,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showEditor(BuildContext context) async {
    // L'éditeur vit dans l'écran (il a le state courant des catégories).
    final screen = context
        .findAncestorStateOfType<_RestaurantMenuScreenState>();
    await screen?._editItem(item);
  }

  Future<void> _confirmDeleteFor(BuildContext context) async {
    final screen = context
        .findAncestorStateOfType<_RestaurantMenuScreenState>();
    await screen?._deleteItem(item);
  }
}
