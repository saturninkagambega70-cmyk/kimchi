import 'package:equatable/equatable.dart';

import '../../../../core/error/errors.dart';
import '../../../auth/domain/entities/auth_session.dart';
import '../../domain/entities/address.dart';

enum AccountStatus { initial, loading, content, failure }

final class AccountState extends Equatable {
  const AccountState({
    this.status = AccountStatus.initial,
    this.user,
    this.displayName,
    this.addresses = const <Address>[],
    this.failure,
  });

  final AccountStatus status;
  final AuthUser? user;
  final String? displayName;
  final List<Address> addresses;
  final Failure? failure;

  /// Un profil sans `AuthUser` est un invité : pas de session simulée.
  bool get isGuest => user == null;
  bool get isLoading => status == AccountStatus.loading;
  bool get hasAddresses => addresses.isNotEmpty;

  AccountState copyWith({
    AccountStatus? status,
    AuthUser? user,
    bool clearUser = false,
    String? displayName,
    bool clearDisplayName = false,
    List<Address>? addresses,
    Failure? failure,
  }) {
    return AccountState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      displayName: clearDisplayName ? null : (displayName ?? this.displayName),
      addresses: addresses ?? this.addresses,
      failure: failure,
    );
  }

  @override
  List<Object?> get props => [status, user, displayName, addresses, failure];
}
