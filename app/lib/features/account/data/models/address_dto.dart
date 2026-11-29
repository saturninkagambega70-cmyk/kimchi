import '../../domain/entities/address.dart';

/// Traduction JSON ↔ entité, confinée à `data/`. L'API renvoie un document
/// Mongoose (`_id`, `userId`, timestamps) ; `userId` est volontairement ignoré.
final class AddressDto {
  const AddressDto._();

  static Map<String, dynamic> body(AddressInput input) => <String, dynamic>{
    'label': input.label.trim(),
    'line': input.line.trim(),
    if (input.zoneId != null && input.zoneId!.trim().isNotEmpty)
      'zoneId': input.zoneId!.trim(),
    if (input.lat != null) 'lat': input.lat!,
    if (input.lng != null) 'lng': input.lng!,
  };

  /// Retourne `null` si le document est incomplet : la data source transforme
  /// alors la réponse en `Failure` au lieu de propager un `TypeError`.
  static Address? fromJson(Map<String, dynamic> json) {
    final rawId = json['_id'] ?? json['id'];
    final id = rawId == null ? null : '$rawId';
    final label = json['label'];
    final line = json['line'];
    if (line is! String || line.trim().isEmpty) return null;
    return Address(
      id: id == null || id.isEmpty ? null : id,
      label: label is String ? label : '',
      line: line.trim(),
      zoneId: _text(json['zoneId']),
      lat: _number(json['lat']),
      lng: _number(json['lng']),
    );
  }

  static String? _text(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static double? _number(Object? value) =>
      value is num ? value.toDouble() : null;
}
