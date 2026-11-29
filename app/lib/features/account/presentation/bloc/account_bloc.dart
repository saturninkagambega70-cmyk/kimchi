import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/errors.dart';
import '../../../auth/domain/entities/auth_session.dart';
import '../../data/profile_storage.dart';
import '../../domain/entities/address.dart';
import '../../domain/repositories/address_repository.dart';
import 'account_event.dart';
import 'account_state.dart';

/// Profil connecté (ou invité) + adresses scopées utilisateur.
/// Le `user` n'est jamais inféré ici : il vient de `AuthBloc` via
/// [AccountStarted.user]. Le nom d'affichage et les adresses invité vivent
/// dans le stockage local ; les adresses connectées passent par la API.
class AccountBloc extends Bloc<AccountEvent, AccountState> {
  AccountBloc({
    required this.addresses,
    required this.profile,
    this.onSignedOut,
  }) : super(const AccountState()) {
    on<AccountStarted>(_onStarted);
    on<AccountNameChanged>(_onNameChanged);
    on<AddressAdded>(_onAddressAdded);
    on<AddressUpdated>(_onAddressUpdated);
    on<AddressRemoved>(_onAddressRemoved);
    on<AccountSignedOut>(_onSignedOut);
    on<OnboardingCompleted>(_onOnboardingCompleted);
  }

  final AddressRepository addresses;
  final ProfileStorage profile;
  final VoidCallback? onSignedOut;

  static const _blankName = ServerFailure(
    'Nom requis',
    statusCode: 422,
    code: 'validation',
  );
  static const _cacheFailure = CacheFailure();

  bool get isGuest => state.isGuest;
  String? get displayName => state.displayName;
  List<Address> get currentAddresses => state.addresses;

  /// Retry explicite pour les écrans en échec (F7).
  void retry([AuthUser? user]) => add(AccountStarted(user: user ?? state.user));

  Future<void> _onStarted(
    AccountStarted event,
    Emitter<AccountState> emit,
  ) async {
    await _load(emit, user: event.user, showLoading: true);
  }

  Future<void> _onNameChanged(
    AccountNameChanged event,
    Emitter<AccountState> emit,
  ) async {
    final name = event.name.trim();
    if (name.isEmpty) {
      emit(state.copyWith(status: AccountStatus.failure, failure: _blankName));
      return;
    }
    emit(state.copyWith(status: AccountStatus.loading, failure: null));
    try {
      await profile.writeName(name);
    } on Object catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(status: AccountStatus.failure, failure: _cacheFailure),
        );
      }
      return;
    }
    if (isClosed) return;
    emit(
      state.copyWith(
        status: AccountStatus.content,
        displayName: name,
        failure: null,
      ),
    );
  }

  Future<void> _onAddressAdded(
    AddressAdded event,
    Emitter<AccountState> emit,
  ) async {
    emit(state.copyWith(status: AccountStatus.loading, failure: null));
    final result = await addresses.create(event.input);
    if (isClosed) return;
    result.when(
      success: (address) => emit(
        state.copyWith(
          status: AccountStatus.content,
          addresses: [...state.addresses, address],
          failure: null,
        ),
      ),
      failure: (failure) =>
          emit(state.copyWith(status: AccountStatus.failure, failure: failure)),
    );
  }

  Future<void> _onAddressUpdated(
    AddressUpdated event,
    Emitter<AccountState> emit,
  ) async {
    emit(state.copyWith(status: AccountStatus.loading, failure: null));
    final result = await addresses.update(event.address);
    if (isClosed) return;
    result.when(
      success: (address) {
        final next = List<Address>.of(state.addresses);
        final index = next.indexWhere(
          (item) =>
              item.id == address.id ||
              (address.id != null && item.id == event.address.id),
        );
        if (index >= 0) {
          next[index] = address;
        } else {
          next.add(address);
        }
        emit(
          state.copyWith(
            status: AccountStatus.content,
            addresses: next,
            failure: null,
          ),
        );
      },
      failure: (failure) =>
          emit(state.copyWith(status: AccountStatus.failure, failure: failure)),
    );
  }

  Future<void> _onAddressRemoved(
    AddressRemoved event,
    Emitter<AccountState> emit,
  ) async {
    emit(state.copyWith(status: AccountStatus.loading, failure: null));
    final result = await addresses.remove(event.id);
    if (isClosed) return;
    result.when(
      success: (_) => emit(
        state.copyWith(
          status: AccountStatus.content,
          addresses: state.addresses
              .where((address) => address.id != event.id)
              .toList(growable: false),
          failure: null,
        ),
      ),
      failure: (failure) =>
          emit(state.copyWith(status: AccountStatus.failure, failure: failure)),
    );
  }

  void _onSignedOut(AccountSignedOut event, Emitter<AccountState> emit) {
    try {
      onSignedOut?.call();
    } on Object catch (_) {
      // La demande de logout reste best-effort : l'UI repasse en invité.
    }
    emit(
      AccountState(
        status: AccountStatus.content,
        displayName: state.displayName,
        failure: null,
      ),
    );
  }

  Future<void> _onOnboardingCompleted(
    OnboardingCompleted event,
    Emitter<AccountState> emit,
  ) async {
    await _load(emit, showLoading: true);
  }

  Future<void> _load(
    Emitter<AccountState> emit, {
    AuthUser? user,
    bool showLoading = true,
  }) async {
    final nextUser = user ?? state.user;
    if (showLoading) {
      emit(state.copyWith(status: AccountStatus.loading, user: nextUser));
    }
    final storedName = await _readName();
    final result = await addresses.list();
    if (isClosed) return;
    final displayName = _pickName(nextUser, storedName);
    result.when(
      success: (list) => emit(
        AccountState(
          status: AccountStatus.content,
          user: nextUser,
          displayName: displayName,
          addresses: list,
        ),
      ),
      failure: (failure) => emit(
        AccountState(
          status: AccountStatus.failure,
          user: nextUser,
          displayName: displayName,
          addresses: state.addresses,
          failure: failure,
        ),
      ),
    );
  }

  Future<String?> _readName() async {
    try {
      return await profile.readName();
    } on Object {
      return null;
    }
  }

  String? _pickName(AuthUser? user, String? stored) {
    final fromAuth = user?.name.trim();
    if (fromAuth != null && fromAuth.isNotEmpty) return fromAuth;
    if (stored != null && stored.trim().isNotEmpty) return stored.trim();
    return null;
  }
}
