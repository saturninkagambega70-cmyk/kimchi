import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/i18n/i18n.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/kimchi_icons.dart';
import '../../../../injection.dart';
import '../../../../widgets/press_scale.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';
import '../widgets/auth_actions.dart';
import '../widgets/auth_field.dart';
import '../widgets/auth_messages.dart';
import 'login_screen.dart';

/// Inscription client — même carte que `partner_signup_screen.dart`, avec
/// name/email/password validés côté client puis envoyés au `AuthBloc`.
class RegisterScreen extends StatelessWidget {
  const RegisterScreen({super.key, this.authBloc});

  final AuthBloc? authBloc;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AuthBloc>.value(
      value: authBloc ?? sl<AuthBloc>(),
      child: const _RegisterView(),
    );
  }
}

class _RegisterView extends StatefulWidget {
  const _RegisterView();

  @override
  State<_RegisterView> createState() => _RegisterViewState();
}

class _RegisterViewState extends State<_RegisterView> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _nameError;
  String? _emailError;
  String? _passwordError;

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    final email = _email.text.trim();
    final password = _password.text;
    setState(() {
      _nameError = name.length >= 2 ? null : t('auth.errors.nameRequired');
      _emailError = _emailPattern.hasMatch(email)
          ? null
          : t('auth.errors.invalidEmail');
      _passwordError = password.length >= 8
          ? null
          : t('auth.errors.passwordTooShort');
    });
    if (_nameError != null || _emailError != null || _passwordError != null) {
      return;
    }
    context.read<AuthBloc>().add(
      AuthRegisterSubmitted(name: name, email: email, password: password),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (previous, current) => current.isAuthenticated,
      listener: (context, state) async {
        // Le compte vient d'être créé : ses commandes invitées deviennent
        // ses commandes, récupérables dans l'historique de l'onglet Commandes.
        await claimGuestOrdersAfterAuth();
        if (context.mounted) Navigator.of(context).maybePop();
      },
      child: Scaffold(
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
        body: BlocBuilder<AuthBloc, AuthState>(
          builder: (context, state) {
            final failure = state.failure;
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),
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
                          LucideIcons.user,
                          size: 28,
                          color: KimchiColors.primary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        t('auth.registerTitle'),
                        textAlign: TextAlign.center,
                        style: KimchiTheme.h1,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        t('auth.registerIntro'),
                        textAlign: TextAlign.center,
                        style: KimchiTheme.body.copyWith(
                          color: KimchiColors.inkSoft,
                        ),
                      ),
                      const SizedBox(height: 20),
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
                            AuthField(
                              label: t('auth.nameLabel'),
                              controller: _name,
                              keyboardType: TextInputType.name,
                              error:
                                  _nameError ?? authFieldError('name', failure),
                              onChanged: (_) =>
                                  setState(() => _nameError = null),
                            ),
                            AuthField(
                              label: t('common.email'),
                              hint: t('auth.emailHint'),
                              controller: _email,
                              keyboardType: TextInputType.emailAddress,
                              error:
                                  _emailError ??
                                  authFieldError('email', failure),
                              onChanged: (_) =>
                                  setState(() => _emailError = null),
                            ),
                            AuthField(
                              label: t('common.password'),
                              hint: t('auth.passwordHint'),
                              controller: _password,
                              obscure: true,
                              error:
                                  _passwordError ??
                                  authFieldError('password', failure),
                              onChanged: (_) =>
                                  setState(() => _passwordError = null),
                            ),
                            if (failure != null)
                              AuthErrorBanner(
                                message: authFailureMessage(failure),
                                onRetry: _submit,
                              ),
                            AuthSubmitButton(
                              label: t('auth.submitRegister'),
                              enabled:
                                  !state.isSubmitting &&
                                  _name.text.isNotEmpty &&
                                  _email.text.isNotEmpty &&
                                  _password.text.isNotEmpty,
                              onTap: _submit,
                            ),
                            if (state.isSubmitting) ...[
                              const SizedBox(height: 8),
                              Text(
                                t('auth.working'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: KimchiColors.inkSoft,
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            PressScale(
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => LoginScreen(
                                    authBloc: context.read<AuthBloc>(),
                                  ),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
                                child: Text(
                                  '${t('auth.haveAccount')} ${t('auth.switchToLogin')}',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: KimchiColors.primary,
                                    decoration: TextDecoration.underline,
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
              ),
            );
          },
        ),
      ),
    );
  }
}
