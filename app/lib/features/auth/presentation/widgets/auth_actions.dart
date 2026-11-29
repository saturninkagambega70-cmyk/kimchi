import 'package:flutter/material.dart';

import '../../../../core/i18n/i18n.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/kimchi_icons.dart';
import '../../../../widgets/press_scale.dart';

/// CTA principal des écrans auth : même pilule rouge que `account_signup`.
class AuthSubmitButton extends StatelessWidget {
  const AuthSubmitButton({
    super.key,
    required this.label,
    required this.onTap,
    this.enabled = true,
  });

  final String label;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: enabled ? onTap : () {},
      child: Opacity(
        opacity: enabled ? 1 : 0.4,
        child: Container(
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: KimchiColors.primary,
            borderRadius: BorderRadius.circular(KimchiRadius.x2l),
            boxShadow: KimchiShadows.card,
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: KimchiColors.ivory,
            ),
          ),
        ),
      ),
    );
  }
}

/// Erreur + réessayer (F7) : on garde le formulaire et ses valeurs.
class AuthErrorBanner extends StatelessWidget {
  const AuthErrorBanner({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: KimchiColors.closedChipBg,
        borderRadius: BorderRadius.circular(KimchiRadius.x2l),
        border: Border.all(
          color: KimchiColors.closedChipFg.withValues(alpha: 0.30),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            LucideIcons.alertCircle,
            size: 18,
            color: KimchiColors.closedChipFg,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: KimchiTheme.body.copyWith(
                fontSize: 14,
                color: KimchiColors.closedChipFg,
              ),
            ),
          ),
          PressScale(
            onTap: onRetry,
            child: Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text(
                t('auth.retry'),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: KimchiColors.closedChipFg,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
