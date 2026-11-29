import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/error/errors.dart';
import 'package:kimchi_client/features/account/data/profile_storage.dart';
import 'package:kimchi_client/features/account/domain/entities/address.dart';
import 'package:kimchi_client/features/account/domain/repositories/address_repository.dart';
import 'package:kimchi_client/features/account/presentation/bloc/account_bloc.dart';
import 'package:kimchi_client/features/account/presentation/bloc/account_event.dart';
import 'package:kimchi_client/features/account/presentation/bloc/account_state.dart';
import 'package:kimchi_client/features/auth/domain/entities/auth_session.dart';

/// Repository/stockage en mémoire : aucun plugin natif, aucune requête réseau.
class StubAddressRepository implements AddressRepository {
  StubAddressRepository({
    List<Address> initial = const <Address>[],
    this.listFailure,
    this.createFailure,
    this.updateFailure,
    this.removeFailure,
  }) : _addresses = List<Address>.of(initial);

  final List<Address> _addresses;
  Failure? listFailure;
  Failure? createFailure;
  Failure? updateFailure;
  Failure? removeFailure;

  int listCalls = 0;
  int createCalls = 0;
  int updateCalls = 0;
  int removeCalls = 0;

  @override
  Future<Result<List<Address>, Failure>> list() async {
    listCalls++;
    return listFailure != null
        ? FailureResult<List<Address>, Failure>(listFailure!)
        : Success<List<Address>, Failure>(List.unmodifiable(_addresses));
  }

  @override
  Future<Result<Address, Failure>> create(AddressInput input) async {
    createCalls++;
    if (createFailure != null) {
      return FailureResult<Address, Failure>(createFailure!);
    }
    final created = Address(
      id: 'a-${_addresses.length + 1}',
      label: input.label,
      line: input.line,
      zoneId: input.zoneId,
      lat: input.lat,
      lng: input.lng,
    );
    _addresses.add(created);
    return Success<Address, Failure>(created);
  }

  @override
  Future<Result<Address, Failure>> update(Address address) async {
    updateCalls++;
    if (updateFailure != null) {
      return FailureResult<Address, Failure>(updateFailure!);
    }
    final index = _addresses.indexWhere((item) => item.id == address.id);
    if (index < 0) {
      _addresses.add(address);
    } else {
      _addresses[index] = address;
    }
    return Success<Address, Failure>(address);
  }

  @override
  Future<Result<void, Failure>> remove(String id) async {
    removeCalls++;
    if (removeFailure != null) {
      return FailureResult<void, Failure>(removeFailure!);
    }
    _addresses.removeWhere((item) => item.id == id);
    return const Success<void, Failure>(null);
  }
}

const _user = AuthUser(
  id: 'u-1',
  email: 'awa@example.test',
  name: 'Awa',
  phone: '+22670000000',
);

const _existing = Address(id: 'a-1', label: 'Maison', line: 'Ouaga 2000');

void main() {
  group('AccountBloc', () {
    blocTest<AccountBloc, AccountState>(
      'AccountStarted : loading puis profil + adresses (session fournie)',
      build: () => AccountBloc(
        addresses: StubAddressRepository(initial: [_existing]),
        profile: InMemoryProfileStorage('Awa'),
      ),
      act: (bloc) => bloc.add(AccountStarted(user: _user)),
      expect: () => [
        isA<AccountState>()
            .having((s) => s.status, 'status', AccountStatus.loading)
            .having((s) => s.user, 'user', _user),
        isA<AccountState>()
            .having((s) => s.status, 'status', AccountStatus.content)
            .having((s) => s.user, 'user', _user)
            .having((s) => s.displayName, 'displayName', 'Awa')
            .having((s) => s.addresses, 'addresses', [_existing]),
      ],
    );

    blocTest<AccountBloc, AccountState>(
      'invité : le nom vient du stockage local, isGuest est vrai',
      build: () => AccountBloc(
        addresses: StubAddressRepository(),
        profile: InMemoryProfileStorage('Invité Kimchi'),
      ),
      act: (bloc) => bloc.add(const AccountStarted()),
      expect: () => [
        isA<AccountState>().having(
          (s) => s.status,
          'status',
          AccountStatus.loading,
        ),
        isA<AccountState>()
            .having((s) => s.status, 'status', AccountStatus.content)
            .having((s) => s.isGuest, 'isGuest', isTrue)
            .having((s) => s.displayName, 'displayName', 'Invité Kimchi'),
      ],
    );

    blocTest<AccountBloc, AccountState>(
      'add : loading puis contenu avec la nouvelle adresse',
      build: () => AccountBloc(
        addresses: StubAddressRepository(initial: [_existing]),
        profile: InMemoryProfileStorage(),
      ),
      seed: () => AccountState(
        status: AccountStatus.content,
        user: _user,
        addresses: [_existing],
      ),
      act: (bloc) => bloc.add(
        const AddressAdded(AddressInput(label: 'Bureau', line: 'Zone 2')),
      ),
      expect: () => [
        isA<AccountState>().having(
          (s) => s.status,
          'status',
          AccountStatus.loading,
        ),
        isA<AccountState>()
            .having((s) => s.status, 'status', AccountStatus.content)
            .having((s) => s.addresses, 'addresses', hasLength(2))
            .having((s) => s.addresses.last.label, 'last label', 'Bureau'),
      ],
    );

    blocTest<AccountBloc, AccountState>(
      'add en échec : failure conservant la liste pour retry',
      build: () => AccountBloc(
        addresses: StubAddressRepository(
          initial: [_existing],
          createFailure: const NetworkFailure(message: 'offline'),
        ),
        profile: InMemoryProfileStorage(),
      ),
      seed: () => const AccountState(
        status: AccountStatus.content,
        addresses: [_existing],
      ),
      act: (bloc) => bloc.add(
        const AddressAdded(AddressInput(label: 'Bureau', line: 'Zone 2')),
      ),
      expect: () => [
        isA<AccountState>().having(
          (s) => s.status,
          'status',
          AccountStatus.loading,
        ),
        isA<AccountState>()
            .having((s) => s.status, 'status', AccountStatus.failure)
            .having((s) => s.failure, 'failure', isA<NetworkFailure>())
            .having((s) => s.addresses, 'addresses', [_existing]),
      ],
    );

    blocTest<AccountBloc, AccountState>(
      'update : remplace l’adresse sans duplication',
      build: () => AccountBloc(
        addresses: StubAddressRepository(initial: [_existing]),
        profile: InMemoryProfileStorage(),
      ),
      seed: () => const AccountState(
        status: AccountStatus.content,
        addresses: [_existing],
      ),
      act: (bloc) =>
          bloc.add(AddressUpdated(_existing.copyWith(label: 'Domicile'))),
      expect: () => [
        isA<AccountState>().having(
          (s) => s.status,
          'status',
          AccountStatus.loading,
        ),
        isA<AccountState>()
            .having((s) => s.status, 'status', AccountStatus.content)
            .having((s) => s.addresses, 'addresses', hasLength(1))
            .having((s) => s.addresses.single.label, 'label', 'Domicile'),
      ],
    );

    blocTest<AccountBloc, AccountState>(
      'update en échec : failure typée',
      build: () => AccountBloc(
        addresses: StubAddressRepository(
          initial: [_existing],
          updateFailure: const ServerFailure(
            'adresse introuvable',
            statusCode: 404,
          ),
        ),
        profile: InMemoryProfileStorage(),
      ),
      seed: () => const AccountState(
        status: AccountStatus.content,
        addresses: [_existing],
      ),
      act: (bloc) => bloc.add(AddressUpdated(_existing)),
      expect: () => [
        isA<AccountState>().having(
          (s) => s.status,
          'status',
          AccountStatus.loading,
        ),
        isA<AccountState>()
            .having((s) => s.status, 'status', AccountStatus.failure)
            .having((s) => s.failure, 'failure', isA<ServerFailure>()),
      ],
    );

    blocTest<AccountBloc, AccountState>(
      'remove : loading puis liste sans l’adresse',
      build: () => AccountBloc(
        addresses: StubAddressRepository(initial: [_existing]),
        profile: InMemoryProfileStorage(),
      ),
      seed: () => const AccountState(
        status: AccountStatus.content,
        addresses: [_existing],
      ),
      act: (bloc) => bloc.add(const AddressRemoved('a-1')),
      expect: () => [
        isA<AccountState>().having(
          (s) => s.status,
          'status',
          AccountStatus.loading,
        ),
        isA<AccountState>()
            .having((s) => s.status, 'status', AccountStatus.content)
            .having((s) => s.addresses, 'addresses', isEmpty),
      ],
    );

    blocTest<AccountBloc, AccountState>(
      'remove en échec : failure typée + retry via AccountStarted',
      build: () {
        final repo = StubAddressRepository(
          initial: [_existing],
          removeFailure: const CacheFailure(),
        );
        return AccountBloc(addresses: repo, profile: InMemoryProfileStorage());
      },
      seed: () => const AccountState(
        status: AccountStatus.content,
        addresses: [_existing],
      ),
      act: (bloc) async {
        bloc.add(const AddressRemoved('a-1'));
        await Future<void>.delayed(const Duration(milliseconds: 10));
        (bloc.addresses as StubAddressRepository).removeFailure = null;
        bloc.add(const AccountStarted());
      },
      expect: () => [
        isA<AccountState>().having(
          (s) => s.status,
          'status',
          AccountStatus.loading,
        ),
        isA<AccountState>()
            .having((s) => s.status, 'status', AccountStatus.failure)
            .having((s) => s.failure, 'failure', isA<CacheFailure>()),
        isA<AccountState>().having(
          (s) => s.status,
          'status',
          AccountStatus.loading,
        ),
        isA<AccountState>().having(
          (s) => s.status,
          'status',
          AccountStatus.content,
        ),
      ],
    );

    blocTest<AccountBloc, AccountState>(
      'AccountSignedOut : callback puis état invité',
      build: () {
        var called = 0;
        return AccountBloc(
          addresses: StubAddressRepository(),
          profile: InMemoryProfileStorage('Awa'),
          onSignedOut: () => called++,
        );
      },
      seed: () => AccountState(status: AccountStatus.content, user: _user),
      act: (bloc) => bloc.add(const AccountSignedOut()),
      expect: () => [
        isA<AccountState>()
            .having((s) => s.status, 'status', AccountStatus.content)
            .having((s) => s.isGuest, 'isGuest', isTrue),
      ],
    );
  });
}
