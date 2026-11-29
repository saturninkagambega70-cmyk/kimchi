import 'package:equatable/equatable.dart';

import '../../../auth/domain/entities/auth_session.dart';
import '../../domain/entities/address.dart';

sealed class AccountEvent extends Equatable {
  const AccountEvent();

  @override
  List<Object?> get props => [];
}

/// Charge profil + adresses. [user] est fourni par l'injection depuis
/// `AuthBloc.state.user` : jamais d'id utilisateur lu dans le body/UI.
/// Sert aussi de retry après un échec.
final class AccountStarted extends AccountEvent {
  const AccountStarted({this.user});

  final AuthUser? user;

  @override
  List<Object?> get props => [user];
}

final class AccountNameChanged extends AccountEvent {
  const AccountNameChanged(this.name);

  final String name;

  @override
  List<Object?> get props => [name];
}

final class AddressAdded extends AccountEvent {
  const AddressAdded(this.input);

  final AddressInput input;

  @override
  List<Object?> get props => [input];
}

final class AddressUpdated extends AccountEvent {
  const AddressUpdated(this.address);

  final Address address;

  @override
  List<Object?> get props => [address];
}

final class AddressRemoved extends AccountEvent {
  const AddressRemoved(this.id);

  final String id;

  @override
  List<Object?> get props => [id];
}

/// Demande au composition root de dispatcher `AuthLoggedOut` sur AuthBloc.
final class AccountSignedOut extends AccountEvent {
  const AccountSignedOut();
}

/// L'onboarding vient d'être terminé : on relit les préférences locales.
final class OnboardingCompleted extends AccountEvent {
  const OnboardingCompleted();
}
