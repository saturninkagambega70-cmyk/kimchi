import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Empty state honnete — portage de `components/kimchi/empty-state.tsx` :
/// une tuile d'icone chaude, un titre clair, une piste humaine, une action
/// facultative. Utilise partout ou un ecran n'a legitimement rien a montrer.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.hint,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? hint;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
      decoration: BoxDecoration(
        color: KimchiColors.surface,
        borderRadius: BorderRadius.circular(KimchiRadius.x3l),
        border: Border.all(
          color: KimchiColors.sandStrong,
          width: 1.4,
          style: BorderStyle.solid,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: KimchiColors.sand,
              borderRadius: BorderRadius.circular(KimchiRadius.x2l),
            ),
            child: Icon(icon, size: 28, color: KimchiColors.primary),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: KimchiTheme.body.copyWith(fontWeight: FontWeight.w600),
          ),
          if (hint != null) ...[
            const SizedBox(height: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 288),
              child: Text(
                hint!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  height: 24 / 14,
                  color: KimchiColors.inkSoft,
                ),
              ),
            ),
          ],
          if (action != null) ...[const SizedBox(height: 8), action!],
        ],
      ),
    );
  }
}
