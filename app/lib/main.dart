import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'app/client_shell.dart';
import 'core/i18n/i18n.dart';
import 'core/layout/kimchi_layout.dart';
import 'core/state/app_state.dart';
import 'core/theme/app_theme.dart';
import 'features/onboarding/onboarding_flow.dart';

/// Kimchi — interface client mobile. Prototype Flutter tire de kimchi-client-web :
/// meme DA (globals.css), meme UI/UX (ecran par ecran), meme i18n FR source.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Barre d'etat lisible sur fond ivoire : transparente, icones sombres.
  // Ne touche pas a la DA applicative (style systeme uniquement).
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    ),
  );
  await I18n.load();
  final state = await AppState.create();
  runApp(KimchiApp(state: state));
}

class KimchiApp extends StatelessWidget {
  const KimchiApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: state,
      child: MaterialApp(
        title: 'Kimchi',
        debugShowCheckedModeBanner: false,
        theme: KimchiTheme.light(),
        scrollBehavior: const KimchiScrollBehavior(),
        builder: (context, child) {
          // Text scale borne pour accessibilite sans casser les layouts.
          final mq = MediaQuery.of(context);
          final scale = mq.textScaler.clamp(
            minScaleFactor: 0.85,
            maxScaleFactor: 1.35,
          );
          return MediaQuery(
            data: mq.copyWith(textScaler: scale),
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: const _FrontDoor(),
      ),
    );
  }
}

/// Porte d'entree web (`app/page.tsx`) : onboarding invite vu une fois, puis le
/// shell. Une session existante irait droit au shell.
class _FrontDoor extends StatelessWidget {
  const _FrontDoor();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child: state.onboarded
          ? const ClientShell(key: ValueKey('shell'))
          : const MaxWidth430(
              key: ValueKey('onboarding'),
              child: OnboardingFlow(),
            ),
    );
  }
}
