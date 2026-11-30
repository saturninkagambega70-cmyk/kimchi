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
import 'register_screen.dart';

/// Écran de connexion email/mot de passe. Reprend la carte et le CTA de
/// `account_signup.dart` / `partner_signup_screen.dart` : aucun changement
/// visuel, seule la source de données passe au `AuthBloc`.
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key, this.authBloc});

  /// Injecté par les tests ou le routeur ; sinon fourni par le root get_it.
  final AuthBloc? authBloc;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AuthBloc>.value(
      value: authBloc ?? sl<AuthBloc>(),
      child: const _LoginView(),
    );
  }
}

class _LoginView extends StatefulWidget {
  const _LoginView();

  @override
  State<_LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<_LoginView> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _emailError;
  String? _passwordError;

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    final email = _email.text.trim();
    final password = _password.text;
    setState(() {
      _emailError = _emailPattern.hasMatch(email)
          ? null
          : t('auth.errors.invalidEmail');
      _passwordError = password.isEmpty
          ? t('auth.errors.passwordRequired')
          : null;
    });
    if (_emailError != null || _passwordError != null) return;
    context.read<AuthBloc>().add(
      AuthLoginSubmitted(email: email, password: password),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (previous, current) => current.isAuthenticated,
      listener: (context, state) async {
        // Un visiteur peut avoir commandé avant de se connecter : on rattache
        // ses commandes au compte avant de refermer l'écran.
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
                          LucideIcons.logIn,
                          size: 28,
                          color: KimchiColors.primary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        t('auth.loginTitle'),
                        textAlign: TextAlign.center,
                        style: KimchiTheme.h1,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        t('auth.loginIntro'),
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
                              label: t('auth.submitLogin'),
                              enabled:
                                  !state.isSubmitting &&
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
                            // Accès explicite à l'inscription : sans ce lien,
                            // l'utilisateur reste bloqué sur la connexion.
                            PressScale(
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => RegisterScreen(
                                    authBloc: context.read<AuthBloc>(),
                                  ),
                                ),
                              ),
                              child: Container(
                                height: 48,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: KimchiColors.surface,
                                  borderRadius: BorderRadius.circular(
                                    KimchiRadius.x2l,
                                  ),
                                  border: Border.all(
                                    color: KimchiColors.sandStrong,
                                  ),
                                ),
                                child: Text(
                                  '${t('auth.noAccount')} ${t('auth.switchToRegister')}',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: KimchiColors.primary,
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
