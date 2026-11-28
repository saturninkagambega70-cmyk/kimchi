import 'package:flutter/material.dart';
import '../../core/theme/kimchi_icons.dart';
import 'package:provider/provider.dart';

import '../../core/data/menu_browse.dart';
import '../../core/i18n/i18n.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/category_icon.dart';
import '../../widgets/dish_list_item.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/press_scale.dart';
import '../../widgets/stagger.dart';

/// Ecran categorie — portage de `categories/[slug]/` : plats de la zone
/// classes par sous-categorie, empty state honnete sinon.
class CategoryScreen extends StatefulWidget {
  const CategoryScreen({super.key, required this.slug, this.initialSub});

  final String slug;
  final String? initialSub;

  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<CategoryScreen> {
  String? _activeSub;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final data = categoryPageData(widget.slug, state.zoneId);

    if (data == null) {
      return Scaffold(
        backgroundColor: KimchiColors.ivory,
        body: Center(
          child: EmptyState(
            icon: LucideIcons.store,
            title: t('client.home.chipEmpty'),
            hint: t('client.home.emptyZoneHint'),
          ),
        ),
      );
    }

    final active =
        _activeSub ??
        (widget.initialSub != null &&
                data.subCategories.contains(widget.initialSub)
            ? widget.initialSub!
            : data.subCategories.first);
    final isAll = active.startsWith('Tous') || active.startsWith('Toutes');
    final visible = isAll
        ? data.items
        : data.items.where((it) => it.subCategory == active).toList();

    return Scaffold(
      backgroundColor: KimchiColors.ivory,
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                PressScale(
                  onTap: () => Navigator.of(context).maybePop(),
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
                      LucideIcons.chevronLeft,
                      color: KimchiColors.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(data.title, style: KimchiTheme.h2),
                      Text(
                        data.description,
                        style: const TextStyle(
                          fontSize: 12,
                          color: KimchiColors.inkSoft,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (data.subCategories.length > 1) ...[
              const SizedBox(height: 16),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: data.subCategories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final sub = data.subCategories[index];
                    final selected = sub == active;
                    return PressScale(
                      onTap: () => setState(() => _activeSub = sub),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: selected
                              ? KimchiColors.deep
                              : KimchiColors.surface,
                          borderRadius: BorderRadius.circular(999),
                          border: selected
                              ? null
                              : Border.all(color: KimchiColors.sandStrong),
                          boxShadow: KimchiShadows.card,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              categoryIcon(sub),
                              size: 14,
                              color: selected
                                  ? KimchiColors.accent
                                  : KimchiColors.primary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              sub,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: selected
                                    ? KimchiColors.ivory
                                    : KimchiColors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 16),
            Text(
              '${visible.length} option${visible.length > 1 ? 's' : ''} disponible${visible.length > 1 ? 's' : ''}',
              style: KimchiTheme.caption.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            if (visible.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Text(
                  'Aucun article trouvé dans cette sous-catégorie.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: KimchiColors.inkSoft),
                ),
              )
            else
              for (final (i, dish) in visible.indexed)
                Stagger(
                  index: i,
                  child: DishListItem(
                    item: dish.item,
                    subtitle: dish.restaurantName,
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

