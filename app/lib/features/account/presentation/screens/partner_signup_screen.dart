import 'package:flutter/material.dart';
import '../../../../core/theme/kimchi_icons.dart';

import '../../../../core/i18n/i18n.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../widgets/press_scale.dart';

/// Inscription restaurant (s18) — portage de `signup/restaurant/page.tsx`.
class PartnerSignupScreen extends StatefulWidget {
  const PartnerSignupScreen({super.key});

  @override
  State<PartnerSignupScreen> createState() => _PartnerSignupScreenState();
}

class _PartnerSignupScreenState extends State<PartnerSignupScreen> {
  final _org = TextEditingController();
  final _restaurant = TextEditingController();
  final _admin = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _submitted = false;

  @override
  void dispose() {
    _org.dispose();
    _restaurant.dispose();
    _admin.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  bool get _valid =>
      _org.text.trim().isNotEmpty &&
      _restaurant.text.trim().isNotEmpty &&
      _admin.text.trim().isNotEmpty &&
      _email.text.trim().isNotEmpty &&
      _password.text.trim().isNotEmpty;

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
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: KimchiColors.sand,
                borderRadius: BorderRadius.circular(KimchiRadius.x2l),
              ),
              child: const Icon(
                LucideIcons.store,
                size: 28,
                color: KimchiColors.primary,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              t('signup.title'),
              textAlign: TextAlign.center,
              style: KimchiTheme.h1,
            ),
            const SizedBox(height: 8),
            Text(
              t('signup.intro'),
              textAlign: TextAlign.center,
              style: KimchiTheme.body.copyWith(color: KimchiColors.inkSoft),
            ),
            const SizedBox(height: 20),
            if (_submitted)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: KimchiColors.success.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(KimchiRadius.x2l),
                  border: Border.all(
                    color: KimchiColors.success.withValues(alpha: 0.30),
                  ),
                ),
                child: Text(
                  t('account.helpPartnerA'),
                  style: KimchiTheme.body.copyWith(fontWeight: FontWeight.w600),
                ),
              )
            else
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: KimchiColors.surface,
                  borderRadius: BorderRadius.circular(KimchiRadius.x3l),
                  border: Border.all(color: KimchiColors.sandStrong),
                  boxShadow: KimchiShadows.card,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _field(_org, t('signup.orgName'), TextInputType.text),
                    _field(
                      _restaurant,
                      t('signup.restaurantName'),
                      TextInputType.text,
                    ),
                    _field(_admin, t('signup.adminName'), TextInputType.name),
                    _field(
                      _email,
                      t('signup.adminEmail'),
                      TextInputType.emailAddress,
                    ),
                    _field(
                      _password,
                      t('signup.adminPassword'),
                      TextInputType.visiblePassword,
                      obscure: true,
                    ),
                    const SizedBox(height: 8),
                    PressScale(
                      onTap: _valid
                          ? () => setState(() => _submitted = true)
                          : () {},
                      child: Opacity(
                        opacity: _valid ? 1 : 0.4,
                        child: Container(
                          height: 48,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: KimchiColors.primary,
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: KimchiShadows.card,
                          ),
                          child: Text(
                            t('signup.submit'),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: KimchiColors.ivory,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    TextInputType type, {
    bool obscure = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: KimchiColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            keyboardType: type,
            obscureText: obscure,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 16, color: KimchiColors.ink),
            decoration: InputDecoration(
              filled: true,
              fillColor: KimchiColors.surface,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(KimchiRadius.lg),
                borderSide: const BorderSide(color: KimchiColors.sandStrong),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(KimchiRadius.lg),
                borderSide: const BorderSide(color: KimchiColors.primary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Mentions legales — le prototype web pointe `/legal` sans page dediee ;
/// on affiche le texte d'aide deja dans le catalogue.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key});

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
        title: Text(t('account.legal'), style: KimchiTheme.h2),
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        child: Text(
          t('account.aboutBody'),
          style: KimchiTheme.body.copyWith(color: KimchiColors.inkSoft),
        ),
      ),
    );
  }
}
