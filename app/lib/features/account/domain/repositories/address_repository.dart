import '../../../../core/error/errors.dart';
import '../entities/address.dart';

/// Contrat d'adresses : distant pour un compte, local pour un invité.
/// Aucune exception ne franchit cette frontière — toujours un [Result].
abstract interface class AddressRepository {
  Future<Result<List<Address>, Failure>> list();

  Future<Result<Address, Failure>> create(AddressInput input);

  /// L'API n'expose pas encore `PATCH /addresses/:id` : l'implémentation
  /// distante fait donc `DELETE` puis `POST` (voir `AddressRepositoryImpl`).
  Future<Result<Address, Failure>> update(Address address);

  Future<Result<void, Failure>> remove(String id);
}
