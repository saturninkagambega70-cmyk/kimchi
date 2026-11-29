import 'package:equatable/equatable.dart';

/// Adresse de livraison — Dart pur : ni Flutter, ni Dio, ni JSON.
/// Le `userId` n'apparaît volontairement pas : l'API le déduit du JWT et
/// l'app ne doit jamais faire confiance à un identifiant venant du client.
class Address extends Equatable {
  const Address({
    this.id,
    required this.label,
    required this.line,
    this.zoneId,
    this.lat,
    this.lng,
  });

  /// `null` pour une adresse locale (invité) ou avant la première synchro.
  final String? id;
  final String label;
  final String line;
  final String? zoneId;
  final double? lat;
  final double? lng;

  Address copyWith({
    String? id,
    String? label,
    String? line,
    String? zoneId,
    double? lat,
    double? lng,
  }) {
    return Address(
      id: id ?? this.id,
      label: label ?? this.label,
      line: line ?? this.line,
      zoneId: zoneId ?? this.zoneId,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
    );
  }

  @override
  List<Object?> get props => [id, label, line, zoneId, lat, lng];
}

/// Données saisies par l'utilisateur. Aucun identifiant, aucun `userId` :
/// l'API est scopée par le token (`requireAuth` + `req.auth.sub`).
class AddressInput extends Equatable {
  const AddressInput({
    required this.label,
    required this.line,
    this.zoneId,
    this.lat,
    this.lng,
  });

  final String label;
  final String line;
  final String? zoneId;
  final double? lat;
  final double? lng;

  @override
  List<Object?> get props => [label, line, zoneId, lat, lng];
}
