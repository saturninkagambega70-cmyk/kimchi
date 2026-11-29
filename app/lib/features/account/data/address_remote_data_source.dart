import '../../../core/network/api_client.dart';
import '../domain/entities/address.dart';
import 'models/address_dto.dart';

/// Accès HTTP aux routes `/addresses` (scope utilisateur côté API via JWT).
/// Tout Dio reste dans [ApiClient] : ici on ne voit que des maps et on lève
/// `FormatException` si le corps ne correspond pas au contrat attendu.
class AddressRemoteDataSource {
  const AddressRemoteDataSource(this._api);

  final ApiClient _api;

  Future<List<Address>> list() async {
    final json = await _api.getJson('/addresses', authenticated: true);
    final data = json['data'];
    final items = switch (data) {
      final List value => value,
      final Map value => value['items'],
      _ => null,
    };
    if (items is! List) {
      throw const FormatException('Réponse API invalide : adresses manquantes');
    }
    return items.map(_one).toList(growable: false);
  }

  Future<Address> create(AddressInput input) async {
    final json = await _api.postJson(
      '/addresses',
      data: AddressDto.body(input),
      authenticated: true,
    );
    return _one(json['data']);
  }

  Future<void> remove(String id) =>
      _api.deleteVoid('/addresses/$id', authenticated: true);

  Address _one(Object? raw) {
    if (raw is! Map) {
      throw const FormatException('Réponse API invalide : adresse manquante');
    }
    final map = raw is Map<String, dynamic>
        ? raw
        : raw.map((key, value) => MapEntry<String, dynamic>('$key', value));
    final address = AddressDto.fromJson(map);
    if (address == null) {
      throw const FormatException('Réponse API invalide : adresse incomplète');
    }
    return address;
  }
}
