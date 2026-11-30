import '../../../core/network/api_client.dart';
import '../../../core/network/api_error_mapper.dart';
import '../domain/entities/partner_request.dart';

/// Accès HTTP aux routes `/partner`. Aucun Dio ici : `ApiClient` mappe les
/// erreurs en `Failure`, cette classe ne manipule que des maps JSON.
class PartnerRemoteDataSource {
  const PartnerRemoteDataSource(this._api);

  final ApiClient _api;

  Future<PartnerRequest> submit(PartnerRequestInput input) async {
    final json = await _api.postJson(
      '/partner/requests',
      data: input.toJson(),
      authenticated: true,
    );
    return fromJson(_data(json));
  }

  Future<PartnerRequest?> mine() async {
    final json = await _api.getJson(
      '/partner/requests/mine',
      authenticated: true,
    );
    final data = asStringKeyedMap(json['data']);
    return data == null ? null : fromJson(data);
  }

  static Map<String, dynamic> _data(Map<String, dynamic> json) {
    final data = asStringKeyedMap(json['data']);
    if (data == null) {
      throw const FormatException('Réponse API invalide : demande manquante');
    }
    return data;
  }

  static PartnerRequest fromJson(Map<String, dynamic> json) {
    final id = json['_id'] ?? json['id'];
    if (id is! String) throw const FormatException('Demande sans identifiant');
    final status = json['status'];
    if (status is! String) throw const FormatException('Demande sans statut');
    return PartnerRequest(
      id: id,
      orgName: _string(json['orgName']),
      restaurantName: _string(json['restaurantName']),
      adminName: _string(json['adminName']),
      email: _string(json['email']),
      zoneId: _string(json['zoneId']),
      status: partnerStatusFrom(status),
      phone: json['phone'] as String?,
    );
  }

  static String _string(Object? value) => value is String ? value : '';
}
