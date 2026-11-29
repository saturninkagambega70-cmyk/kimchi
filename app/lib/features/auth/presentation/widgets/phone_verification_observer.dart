import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../checkout/presentation/bloc/delivery_cubit.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_state.dart';

/// La preuve d'OTP du checkout est locale et rattachée à une identité.
/// Tout changement d'identité (logout, `AuthSessionExpired`, connexion ou
/// création d'un autre compte) l'efface : un nouveau compte ne peut pas
/// hériter du « Numéro vérifié » du précédent.
class PhoneVerificationObserver extends StatefulWidget {
  const PhoneVerificationObserver({super.key, required this.child});

  final Widget child;

  @override
  State<PhoneVerificationObserver> createState() =>
      _PhoneVerificationObserverState();
}

class _PhoneVerificationObserverState extends State<PhoneVerificationObserver> {
  String? _identity;

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (previous, current) =>
          current.status == AuthStatus.guest ||
          current.status == AuthStatus.authenticated,
      listener: (context, state) {
        final identity = state.user?.id;
        // Déconnexion ET expiration de session finissent en `guest` : on
        // purge même si l'état invité était déjà affiché avant l'événement.
        if (state.isGuest || identity != _identity) {
          _identity = identity;
          context.read<DeliveryCubit?>()?.clearPhoneVerification();
        }
      },
      child: widget.child,
    );
  }
}
