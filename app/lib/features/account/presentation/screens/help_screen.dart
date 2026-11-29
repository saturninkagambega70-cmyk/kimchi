import 'package:flutter/material.dart';
import '../../../../core/theme/kimchi_icons.dart';

import '../../../../core/i18n/i18n.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../widgets/press_scale.dart';
import 'partner_signup_screen.dart';

/// Aide — portage de `account/aide/page.tsx` : les reponses utiles, sans
/// jargon (FAQ accordions).
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  static const _faq = [
    ('account.helpOrderQ', 'account.helpOrderA'),
    ('account.helpPayQ', 'account.helpPayA'),
    ('account.helpZoneQ', 'account.helpZoneA'),
    ('account.helpAccountQ', 'account.helpAccountA'),
    ('account.helpPartnerQ', 'account.helpPartnerA'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KimchiColors.ivory,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: PressScale(
            onTap: () => Navigator.of(context).maybePop(),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: KimchiColors.surface,
                shape: BoxShape.circle,
                boxShadow: KimchiShadows.card,
              ),
              child: const Icon(
                LucideIcons.chevronLeft,
                color: KimchiColors.ink,
              ),
            ),
          ),
        ),
        title: Text(t('account.helpTitle'), style: KimchiTheme.h2),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t('account.helpIntro'),
              style: const TextStyle(fontSize: 12, color: KimchiColors.inkSoft),
            ),
            const SizedBox(height: 12),
            Text(
              t('account.aboutBody'),
              style: KimchiTheme.body.copyWith(color: KimchiColors.inkSoft),
            ),
            const SizedBox(height: 20),
            for (final (q, a) in _faq)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _FaqTile(question: t(q), answer: t(a)),
              ),
            const SizedBox(height: 8),
            PressScale(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PartnerSignupScreen()),
              ),
              child: Container(
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: KimchiColors.primary,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: KimchiShadows.card,
                ),
                child: Text(
                  t('account.partnerCta'),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: KimchiColors.ivory,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FaqTile extends StatelessWidget {
  const _FaqTile({required this.question, required this.answer});

  final String question;
  final String answer;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: Container(
        decoration: BoxDecoration(
          color: KimchiColors.surface,
          borderRadius: BorderRadius.circular(KimchiRadius.x2l),
          border: Border.all(color: KimchiColors.sandStrong),
          boxShadow: KimchiShadows.card,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(KimchiRadius.x2l),
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 16),
            iconColor: KimchiColors.primary,
            collapsedIconColor: KimchiColors.inkSoft,
            title: Text(
              question,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: KimchiColors.ink,
              ),
            ),
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                alignment: Alignment.centerLeft,
                child: Text(
                  answer,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 21 / 13,
                    color: KimchiColors.inkSoft,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
