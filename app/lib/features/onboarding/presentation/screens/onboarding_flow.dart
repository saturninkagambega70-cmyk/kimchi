import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/kimchi_icons.dart';

import '../../../../app/navigation.dart';
import '../../../../core/i18n/i18n.dart';
import '../../../../core/models/models.dart';
import '../../../../core/data/catalog.dart';
import '../../../../injection.dart';
import '../../../account/presentation/bloc/account_bloc.dart';
import '../../../account/presentation/bloc/account_event.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_event.dart';
import '../../../auth/presentation/screens/login_screen.dart';
import '../../../auth/presentation/screens/register_screen.dart';
import '../../../auth/presentation/widgets/auth_messages.dart';
import '../../../catalog/presentation/bloc/zone_cubit.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../widgets/press_scale.dart';
import '../../../../widgets/kimchi_mark.dart';
import 'onboarding_screen.dart';
import '../bloc/onboarding_cubit.dart';

/// Onboarding invite (porte d'entree) — portage de `onboarding-flow.tsx` :
/// welcome → values → zone → phone → otp → done. Chaque etape gagne sa place :
/// la photo et le texte construisent la confiance, le choix de zone est le vrai
/// mecanisme de livraison (pas de fausse invite GPS), le compte est facultatif
/// — l'invite commande sans compte (BR-09).
class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({super.key});

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

enum _Step { welcome, pillars, zone, phone, otp, done }

class _OnboardingFlowState extends State<OnboardingFlow> {
  _Step _step = _Step.welcome;
  String _zoneId = 'ouaga-2000';

  /// Zones de l'API quand le composition root est disponible ; le catalogue
  /// local sert de repli pour les tests/widgets isolés.
  ZoneCubit? _zoneCubit;
  StreamSubscription<ZoneState>? _zoneSubscription;
  List<ClientZone> _zones = Catalog.zones;

  /// Flag local d'onboarding + zone choisie. Fourni par le routeur via
  /// `BlocProvider`, ou récupéré depuis le composition root en fallback.
  OnboardingCubit? _onboarding;
  StreamSubscription<OnboardingState>? _onboardingSubscription;

  // Formulaire (email / mot de passe) — comme le web.
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _showPassword = false;

  // OTP.
  static const _otpLength = 6;
  late final List<TextEditingController> _digitControllers;
  late final List<FocusNode> _digitFocus;
  int _cooldown = 0;
  Timer? _cooldownTimer;
  bool _verifying = false;

  @override
  void initState() {
    super.initState();
    _digitControllers = List.generate(
      _otpLength,
      (_) => TextEditingController(),
    );
    _digitFocus = List.generate(_otpLength, (_) => FocusNode());
    try {
      // BlocProvider posé par le routeur quand il est disponible.
      _onboarding = context.read<OnboardingCubit>();
    } on Object {
      // Sinon, instance unique du composition root (tests / widgets isolés).
      _onboarding = sl.isRegistered<OnboardingCubit>()
          ? sl<OnboardingCubit>()
          : null;
    }
    if (_onboarding != null) {
      _zoneId = _onboarding!.state.zoneId;
      _onboardingSubscription = _onboarding!.stream.listen((state) {
        if (!mounted || state.zoneId == _zoneId) return;
        setState(() => _zoneId = state.zoneId);
      });
      _onboarding!.load();
    }
    if (sl.isRegistered<ZoneCubit>()) {
      _zoneCubit = sl<ZoneCubit>()..load();
      _zoneSubscription = _zoneCubit!.stream.listen((state) {
        if (!mounted || state.zones.isEmpty) return;
        setState(() {
          _zones = state.zones
              .map(
                (z) => ClientZone(id: z.id, lat: z.centerLat, lng: z.centerLng),
              )
              .toList(growable: false);
        });
      });
    }
  }

  @override
  void dispose() {
    _onboardingSubscription?.cancel();
    // Le cubit appartient au BlocProvider/get_it : on ne le ferme pas ici.
    _zoneSubscription?.cancel();
    _zoneCubit?.close();
    _cooldownTimer?.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    for (final c in _digitControllers) {
      c.dispose();
    }
    for (final f in _digitFocus) {
      f.dispose();
    }
    super.dispose();
  }

  void _go(_Step step) => setState(() => _step = step);

  void _back() {
    switch (_step) {
      case _Step.pillars:
        _go(_Step.welcome);
      case _Step.zone:
        _go(_Step.pillars);
      case _Step.phone:
        _go(_Step.welcome);
      case _Step.otp:
        _go(_Step.phone);
      default:
        break;
    }
  }

  void _pickZone(String id) {
    setState(() => _zoneId = id);
    // Persistance via OnboardingCubit : aucun Provider/AppState ici.
    _onboarding?.selectZone(id);
  }

  /// Prototype : simule l'envoi SMS — compte a rebours de renvoi de 60 s.
  void _sendCode() {
    setState(() {
      _cooldown = 60;
      for (final c in _digitControllers) {
        c.clear();
      }
    });
    _go(_Step.otp);
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_cooldown <= 0) {
        timer.cancel();
        return;
      }
      setState(() => _cooldown--);
    });
  }

  /// Prototype : tout code a 6 chiffres verifie — le SMS est simule.
  Future<void> _verifyCode() async {
    if (_verifying) return;
    final code = _digitControllers.map((c) => c.text).join();
    if (code.length < _otpLength) return;
    setState(() => _verifying = true);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    // Aucune session fictive : le vrai login passe par /auth/login. Le code
    // OTP ne fait ici que valider la saisie avant l'écran de fin.
    setState(() => _verifying = false);
    _go(_Step.done);
  }

  Future<void> _finish() async {
    await _onboarding?.completeOnboarding();
    if (!mounted) return;
    // Le profil relit ses préférences locales après l'onboarding.
    try {
      context.read<AccountBloc>().add(const OnboardingCompleted());
    } on Object {
      // Écran isolé sans AccountBloc : le flag local reste persistant.
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go('/home');
      return;
    }
    final nav = Navigator.of(context);
    if (nav.canPop()) nav.pop();
  }

  AuthBloc? _authBloc() {
    try {
      return context.read<AuthBloc>();
    } on ProviderNotFoundException {
      return sl.isRegistered<AuthBloc>() ? sl<AuthBloc>() : null;
    }
  }

  /// Connexion réelle : plus de session fictive ni de faux code SMS. Les
  /// champs email/mot de passe de cette étape alimentent `AuthBloc`.
  Future<void> _login() async {
    final bloc = _authBloc();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (bloc == null || email.isEmpty || password.isEmpty) {
      // Saisie incomplète (ou écran isolé sans bloc) : le vrai écran de
      // connexion valide les champs et donne aussi accès à l'inscription.
      await pushTakeover<void>(context, LoginScreen(authBloc: bloc));
      if (mounted && bloc?.state.isAuthenticated == true) _finish();
      return;
    }
    if (bloc.state.isAuthenticated) {
      _finish();
      return;
    }
    final settled = bloc.stream.firstWhere(
      (state) => state.isAuthenticated || state.failure != null,
    );
    bloc.add(AuthLoginSubmitted(email: email, password: password));
    final state = await settled;
    if (!mounted) return;
    if (state.isAuthenticated) {
      _finish();
    } else if (state.failure != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(authFailureMessage(state.failure!))),
      );
    }
  }

  /// Lien d'inscription : `POST /auth/register` passe par le même AuthBloc.
  Future<void> _register() async {
    final bloc = _authBloc();
    await pushTakeover<void>(context, RegisterScreen(authBloc: bloc));
    if (mounted && bloc?.state.isAuthenticated == true) _finish();
  }

  double get _progress => switch (_step) {
    _Step.welcome || _Step.phone => 0.08,
    _Step.pillars => 0.25,
    _Step.zone => 0.50,
    _Step.otp => 0.75,
    _Step.done => 1.0,
  };

  @override
  Widget build(BuildContext context) {
    if (_step == _Step.welcome) {
      return OnboardingScreen(
        onGuest: _finish,
        onSignup: () => _go(_Step.phone),
      );
    }

    final showChrome = _step != _Step.phone && _step != _Step.done;

    return Scaffold(
      backgroundColor: KimchiColors.backgroundWarm,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showChrome)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Row(
                  children: [
                    _BackButton(onTap: _back),
                    const SizedBox(width: 12),
                    Expanded(child: _ProgressBar(value: _progress)),
                  ],
                ),
              ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0.06, 0),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: switch (_step) {
                  _Step.welcome => _WelcomeStep(
                    key: const ValueKey('welcome'),
                    onGuest: _finish,
                    onSignup: () => _go(_Step.phone),
                  ),
                  _Step.pillars => _ValuesStep(
                    key: const ValueKey('values'),
                    onNext: () => _go(_Step.zone),
                  ),
                  _Step.zone => _ZoneStep(
                    key: const ValueKey('zone'),
                    zoneId: _zoneId,
                    zones: _zones,
                    onPick: _pickZone,
                    onCta: () => _go(_Step.phone),
                  ),
                  _Step.phone => _PhoneStep(
                    key: const ValueKey('phone'),
                    emailController: _emailController,
                    passwordController: _passwordController,
                    showPassword: _showPassword,
                    onTogglePassword: () =>
                        setState(() => _showPassword = !_showPassword),
                    onBack: _back,
                    onLogin: _login,
                    onRegister: _register,
                  ),
                  _Step.otp => _OtpStep(
                    key: const ValueKey('otp'),
                    controllers: _digitControllers,
                    focusNodes: _digitFocus,
                    cooldown: _cooldown,
                    verifying: _verifying,
                    onCodeComplete: _verifyCode,
                    onBack: _back,
                    onResend: _cooldown <= 0 ? _sendCode : null,
                    onEditPhone: () => _go(_Step.phone),
                    onSkip: _finish,
                  ),
                  _Step.done => _DoneStep(
                    key: const ValueKey('done'),
                    onCta: _finish,
                  ),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bouton retour flottant — pilule surface, ombre card, scale au press.
class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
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
          size: 22,
          color: KimchiColors.ink,
        ),
      ),
    );
  }
}

/// Barre de progression animee — piste sand, remplissage primary (ease-spring).
class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 6,
      decoration: BoxDecoration(
        color: KimchiColors.sand,
        borderRadius: BorderRadius.circular(999),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: Align(
          alignment: Alignment.centerLeft,
          child: AnimatedFractionallySizedBox(
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeOutCubic,
            widthFactor: value.clamp(0.08, 1.0),
            child: Container(color: KimchiColors.primary),
          ),
        ),
      ),
    );
  }
}

/// Étape welcome — héro immersif rouge plein écran + carte contenu blanche.
///
/// Architecture :
///   ┌──────────────────┐  ← flex 58 — zone hero rouge
///   │  logo pill       │    mascotte centrée, logo Kimchi en overlay top-left
///   │  [mascotte]      │
///   └──────────────────┘
///   ┌──────────────────┐  ← flex 42 — carte contenu blanche
///   │  Titre 28sp w900 │    coins ronds en haut, padding 28/32
///   │  Sous-titre      │
///   │  [CTA dark]      │
///   │  [CTA outline]   │
///   └──────────────────┘
class _WelcomeStep extends StatelessWidget {
  const _WelcomeStep({
    super.key,
    required this.onGuest,
    required this.onSignup,
  });

  final VoidCallback onGuest;
  final VoidCallback onSignup;

  @override
  Widget build(BuildContext context) {
    return OnboardingScreen(onGuest: onGuest, onSignup: onSignup);
  }
}

/// CTA principal — pilule `kimchi-deep`, texte ivory (comme le web).
class _PrimaryCta extends StatelessWidget {
  const _PrimaryCta({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: KimchiColors.deep,
          borderRadius: BorderRadius.circular(KimchiRadius.x2l),
          boxShadow: KimchiShadows.card,
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: KimchiColors.ivory,
          ),
        ),
      ),
    );
  }
}

/// Etape values — triptyque photo + les trois piliers de confiance.
class _ValuesStep extends StatelessWidget {
  const _ValuesStep({super.key, required this.onNext});

  final VoidCallback onNext;

  static const _pillars = [
    (
      LucideIcons.store,
      'client.onboarding.values.tablesTitle',
      'client.onboarding.values.tablesBody',
    ),
    (
      LucideIcons.shieldCheck,
      'client.onboarding.values.moneyTitle',
      'client.onboarding.values.moneyBody',
    ),
    (
      LucideIcons.bike,
      'client.onboarding.values.trackingTitle',
      'client.onboarding.values.trackingBody',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    for (final (i, photo) in [
                      'assets/photos/riz-gras.jpg',
                      'assets/photos/to-gombo.jpg',
                      'assets/photos/bissap.jpg',
                    ].indexed)
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(
                              KimchiRadius.x2l,
                            ),
                            child: AspectRatio(
                              aspectRatio: 1,
                              child: Image.asset(photo, fit: BoxFit.cover),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                Text(
                  t('client.onboarding.values.title'),
                  style: KimchiTheme.h1,
                ),
                const SizedBox(height: 20),
                for (final (icon, titleKey, bodyKey) in _pillars)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: KimchiColors.sand,
                            borderRadius: BorderRadius.circular(
                              KimchiRadius.x2l,
                            ),
                          ),
                          child: Icon(
                            icon,
                            size: 24,
                            color: KimchiColors.primary,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t(titleKey),
                                style: KimchiTheme.body.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                t(bodyKey),
                                style: const TextStyle(
                                  fontSize: 14,
                                  height: 24 / 14,
                                  color: KimchiColors.inkSoft,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: _PrimaryCta(label: t('client.onboarding.next'), onTap: onNext),
        ),
      ],
    );
  }
}

/// Etape zone — radiogroupe honnete : le repere est choisi, pas geolocalise.
class _ZoneStep extends StatelessWidget {
  const _ZoneStep({
    super.key,
    required this.zoneId,
    required this.zones,
    required this.onPick,
    required this.onCta,
  });

  final String zoneId;
  final List<ClientZone> zones;
  final void Function(String) onPick;
  final VoidCallback onCta;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t('client.onboarding.zone.title'), style: KimchiTheme.h1),
          const SizedBox(height: 8),
          Text(
            t('client.onboarding.zone.body'),
            style: KimchiTheme.body.copyWith(color: KimchiColors.inkSoft),
          ),
          const SizedBox(height: 24),
          for (final zone in zones)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _ZoneOption(
                label: t('client.zones.${zone.id}'),
                selected: zone.id == zoneId,
                onTap: () => onPick(zone.id),
              ),
            ),
          const Spacer(),
          _PrimaryCta(label: t('client.onboarding.zone.cta'), onTap: onCta),
        ],
      ),
    );
  }
}

class _ZoneOption extends StatelessWidget {
  const _ZoneOption({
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
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: KimchiColors.surface,
          borderRadius: BorderRadius.circular(KimchiRadius.x2l),
          border: Border.all(
            color: selected ? KimchiColors.primary : KimchiColors.sandStrong,
            width: selected ? 1.6 : 1,
          ),
          boxShadow: KimchiShadows.card,
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: selected ? KimchiColors.primary : KimchiColors.sand,
                borderRadius: BorderRadius.circular(KimchiRadius.lg),
              ),
              child: Icon(
                LucideIcons.mapPin,
                size: 20,
                color: selected ? KimchiColors.ivory : KimchiColors.inkSoft,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                label,
                style: KimchiTheme.body.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: selected ? KimchiColors.primary : Colors.transparent,
                shape: BoxShape.circle,
                border: selected
                    ? null
                    : Border.all(color: KimchiColors.sandStrong),
              ),
              child: selected
                  ? const Icon(
                      LucideIcons.check,
                      size: 14,
                      color: KimchiColors.ivory,
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// Etape phone — bandeau primary avec vague, formulaire email/mot de passe.
/// Les chaines sont reproduites telles quelles du web (elles y sont aussi en
/// dur dans le prototype).
class _PhoneStep extends StatelessWidget {
  const _PhoneStep({
    super.key,
    required this.emailController,
    required this.passwordController,
    required this.showPassword,
    required this.onTogglePassword,
    required this.onBack,
    required this.onLogin,
    required this.onRegister,
  });

  final TextEditingController emailController;
  final TextEditingController passwordController;
  final bool showPassword;
  final VoidCallback onTogglePassword;
  final VoidCallback onBack;
  final VoidCallback onLogin;
  final VoidCallback onRegister;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── En-tête propre ivory — retour + logo centré + aide ──────────────
          Container(
            color: KimchiColors.backgroundWarm,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              children: [
                // Bouton retour — pilule dark
                PressScale(
                  onTap: onBack,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: KimchiColors.deep,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: KimchiShadows.card,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          LucideIcons.chevronLeft,
                          size: 16,
                          color: KimchiColors.ivory,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          t('common.back'),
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
                // Logo Kimchi centré
                const Expanded(child: Center(child: KimchiMark(size: 28))),
                // Aide — discret
                Text(
                  t('common.help'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: KimchiColors.inkSoft,
                  ),
                ),
              ],
            ),
          ),
          // Séparateur subtil
          const Divider(height: 1, color: KimchiColors.sandStrong),
          // ── Formulaire ──────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Titre — 28sp w900
                Text(
                  t('client.onboarding.phone.title'),
                  style: const TextStyle(
                    fontSize: 28,
                    height: 36 / 28,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.56,
                    color: KimchiColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                // Sous-titre
                Text(
                  t('client.onboarding.phone.body'),
                  style: const TextStyle(
                    fontSize: 14,
                    height: 22 / 14,
                    color: KimchiColors.inkSoft,
                  ),
                ),
                const SizedBox(height: 28),
                // Champ email
                _FieldLabel(t('common.email')),
                const SizedBox(height: 6),
                _KimchiTextField(
                  controller: emailController,
                  hint: 'nom@exemple.com',
                  keyboard: TextInputType.emailAddress,
                ),
                const SizedBox(height: 16),
                // Champ mot de passe
                _FieldLabel(t('common.password')),
                const SizedBox(height: 6),
                _KimchiTextField(
                  controller: passwordController,
                  hint: '••••••••',
                  obscure: !showPassword,
                  onToggleObscure: onTogglePassword,
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    t('common.forgotPassword'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: KimchiColors.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                // CTA principal
                _PrimaryCta(label: t('account.signIn'), onTap: onLogin),
                const SizedBox(height: 12),
                // Inscription réelle via POST /auth/register.
                PressScale(
                  onTap: onRegister,
                  child: Container(
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: KimchiColors.surface,
                      borderRadius: BorderRadius.circular(KimchiRadius.x2l),
                      border: Border.all(color: KimchiColors.sandStrong),
                    ),
                    child: Text(
                      '${t('auth.noAccount')} ${t('auth.switchToRegister')}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: KimchiColors.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                // Séparateur « ou »
                const Row(
                  children: [
                    Expanded(child: Divider(color: KimchiColors.sandStrong)),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        'ou',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 1,
                          color: KimchiColors.inkSoft,
                        ),
                      ),
                    ),
                    Expanded(child: Divider(color: KimchiColors.sandStrong)),
                  ],
                ),
                const SizedBox(height: 16),
                // Bouton Google — message honnête : pas de OAuth critiques
                // dans cette version, on ne simule jamais une connexion.
                PressScale(
                  onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(t('common.googleUnavailable'))),
                  ),
                  child: Container(
                    height: 56,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: KimchiColors.surface,
                      borderRadius: BorderRadius.circular(KimchiRadius.x2l),
                      border: Border.all(color: KimchiColors.sandStrong),
                      boxShadow: KimchiShadows.card,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          LucideIcons.chrome,
                          size: 22,
                          color: KimchiColors.ink,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          t('common.continueWithGoogle'),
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
                const SizedBox(height: 28),
                Text(
                  t('client.onboarding.phone.optional'),
                  textAlign: TextAlign.center,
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
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.8,
        color: KimchiColors.inkSoft,
      ),
    );
  }
}

class _KimchiTextField extends StatelessWidget {
  const _KimchiTextField({
    required this.controller,
    required this.hint,
    this.obscure = false,
    this.keyboard,
    this.onToggleObscure,
  });

  final TextEditingController controller;
  final String hint;
  final bool obscure;
  final TextInputType? keyboard;
  final VoidCallback? onToggleObscure;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboard,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w500,
        color: KimchiColors.ink,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(
          color: KimchiColors.inkSoft.withValues(alpha: 0.4),
        ),
        filled: true,
        fillColor: KimchiColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 18,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KimchiRadius.x2l),
          borderSide: const BorderSide(color: KimchiColors.sandStrong),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(KimchiRadius.x2l),
          borderSide: const BorderSide(color: KimchiColors.primary, width: 1.6),
        ),
        suffixIcon: onToggleObscure == null
            ? null
            : IconButton(
                onPressed: onToggleObscure,
                icon: Icon(
                  obscure ? LucideIcons.eye : LucideIcons.eyeOff,
                  color: KimchiColors.inkSoft.withValues(alpha: 0.7),
                ),
              ),
      ),
    );
  }
}

/// Etape otp — six cases, auto-avance, renvoi avec compte a rebours.
class _OtpStep extends StatelessWidget {
  const _OtpStep({
    super.key,
    required this.controllers,
    required this.focusNodes,
    required this.cooldown,
    required this.verifying,
    required this.onCodeComplete,
    required this.onBack,
    required this.onResend,
    required this.onEditPhone,
    required this.onSkip,
  });

  final List<TextEditingController> controllers;
  final List<FocusNode> focusNodes;
  final int cooldown;
  final bool verifying;
  final Future<void> Function() onCodeComplete;
  final VoidCallback onBack;
  final VoidCallback? onResend;
  final VoidCallback onEditPhone;
  final VoidCallback onSkip;

  void _onDigit(int index, String raw) {
    final clean = raw.replaceAll(RegExp(r'\D'), '');
    if (clean.length > 1) {
      // Colle d'un bloc : remplit depuis la case courante.
      for (var i = 0; i < controllers.length; i++) {
        controllers[i].text = i < clean.length ? clean[i] : '';
      }
      if (clean.length >= controllers.length) {
        focusNodes.last.unfocus();
        onCodeComplete();
      } else {
        focusNodes[clean.length.clamp(0, controllers.length - 1)]
            .requestFocus();
      }
      return;
    }
    controllers[index].text = clean;
    if (clean.isNotEmpty && index < controllers.length - 1) {
      focusNodes[index + 1].requestFocus();
    }
    if (controllers.map((c) => c.text).join().length == controllers.length) {
      focusNodes.last.unfocus();
      onCodeComplete();
    }
  }

  @override
  Widget build(BuildContext context) {
    final code = controllers.map((c) => c.text).join();
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t('client.onboarding.otp.title'), style: KimchiTheme.h1),
          const SizedBox(height: 8),
          Text(
            t('client.onboarding.otp.body', {'phone': '+226 70 00 00 00'}),
            style: KimchiTheme.body.copyWith(color: KimchiColors.inkSoft),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              for (var i = 0; i < controllers.length; i++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(left: i == 0 ? 0 : 8),
                    child: _DigitBox(
                      controller: controllers[i],
                      focusNode: focusNodes[i],
                      verifying: verifying,
                      onChanged: (v) => _onDigit(i, v),
                      onBackspaceAtEmpty: () {
                        if (i > 0 && controllers[i].text.isEmpty) {
                          focusNodes[i - 1].requestFocus();
                        } else if (i == 0) {
                          onBack();
                        }
                      },
                    ),
                  ),
                ),
            ],
          ),
          if (verifying) ...[
            const SizedBox(height: 16),
            Text(
              '${t('client.checkout.payVerifying')}…',
              style: const TextStyle(fontSize: 14, color: KimchiColors.inkSoft),
            ),
          ],
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              PressScale(
                onTap: onEditPhone,
                child: Text(
                  t('client.onboarding.otp.editPhone'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: KimchiColors.ink,
                    decoration: TextDecoration.underline,
                    decorationColor: KimchiColors.ink,
                  ),
                ),
              ),
              PressScale(
                onTap: onResend ?? () {},
                child: Text(
                  cooldown > 0
                      ? t('client.onboarding.otp.resendCooldown', {
                          's': cooldown,
                        })
                      : t('client.onboarding.otp.resend'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: onResend == null
                        ? KimchiColors.inkSoft
                        : KimchiColors.primary,
                    decoration: onResend == null
                        ? null
                        : TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
          if (code.length == 6) const SizedBox(height: 24),
          _GhostCta(label: t('client.onboarding.skip'), onTap: onSkip),
        ],
      ),
    );
  }
}

class _DigitBox extends StatelessWidget {
  const _DigitBox({
    required this.controller,
    required this.focusNode,
    required this.verifying,
    required this.onChanged,
    required this.onBackspaceAtEmpty,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool verifying;
  final ValueChanged<String> onChanged;
  final VoidCallback onBackspaceAtEmpty;

  @override
  Widget build(BuildContext context) {
    final filled = controller.text.isNotEmpty;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 600),
      opacity: verifying ? 0.45 : 1,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        maxLength: 6,
        style: const TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w600,
          color: KimchiColors.ink,
        ),
        cursorColor: KimchiColors.primary,
        decoration: InputDecoration(
          counterText: '',
          filled: true,
          fillColor: KimchiColors.surface,
          contentPadding: const EdgeInsets.symmetric(vertical: 20),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(KimchiRadius.x2l),
            borderSide: BorderSide(
              color: filled ? KimchiColors.primary : KimchiColors.sandStrong,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(KimchiRadius.x2l),
            borderSide: const BorderSide(
              color: KimchiColors.primary,
              width: 1.8,
            ),
          ),
        ),
        onChanged: onChanged,
        onTapOutside: (_) => focusNode.unfocus(),
      ),
    );
  }
}

/// CTA discret — bordure sand-strong, texte inkSoft (bouton skip du web).
class _GhostCta extends StatelessWidget {
  const _GhostCta({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(KimchiRadius.x2l),
          border: Border.all(color: KimchiColors.sandStrong),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: KimchiColors.inkSoft,
          ),
        ),
      ),
    );
  }
}

/// Etape done — cercle success qui pulse, check pop, CTA final deep.
class _DoneStep extends StatefulWidget {
  const _DoneStep({super.key, required this.onCta});

  final VoidCallback onCta;

  @override
  State<_DoneStep> createState() => _DoneStepState();
}

class _DoneStepState extends State<_DoneStep>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pop;

  @override
  void initState() {
    super.initState();
    _pop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    )..forward();
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Spacer(),
        // Cercle success avec halo qui pulse (ping).
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: KimchiColors.success.withValues(alpha: 0.3),
                shape: BoxShape.circle,
              ),
            ),
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: KimchiColors.success,
                shape: BoxShape.circle,
                boxShadow: KimchiShadows.lift,
              ),
              child: ScaleTransition(
                scale: TweenSequence<double>(
                  [
                    TweenSequenceItem(
                      tween: Tween(begin: 0.4, end: 1.1),
                      weight: 60,
                    ),
                    TweenSequenceItem(
                      tween: Tween(begin: 1.1, end: 1.0),
                      weight: 40,
                    ),
                  ],
                ).animate(CurvedAnimation(parent: _pop, curve: Curves.easeOut)),
                child: const Icon(
                  LucideIcons.check,
                  size: 40,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          t('client.onboarding.done.title'),
          style: KimchiTheme.h1,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          t('client.onboarding.done.body'),
          textAlign: TextAlign.center,
          style: KimchiTheme.body.copyWith(color: KimchiColors.inkSoft),
        ),
        const SizedBox(height: 24),
        const KimchiMark(size: 32),
        const Spacer(),
        _PrimaryCta(
          label: t('client.onboarding.done.cta'),
          onTap: widget.onCta,
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}
