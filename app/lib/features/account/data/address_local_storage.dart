import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/entities/address.dart';

/// Stockage des adresses de l'invité (BR-09) : aucun token ⇒ aucune API.
/// Les comptes utilisent [AddressRemoteDataSource] à la place.
abstract interface class AddressLocalStorage {
  Future<List<Address>> readAll();
  Future<void> saveAll(List<Address> addresses);
}

class InMemoryAddressLocalStorage implements AddressLocalStorage {
  InMemoryAddressLocalStorage([List<Address> initial = const <Address>[]])
    : _addresses = List<Address>.of(initial);

  List<Address> _addresses;

  List<Address> get snapshot => List.unmodifiable(_addresses);

  @override
  Future<List<Address>> readAll() async => List.unmodifiable(_addresses);

  @override
  Future<void> saveAll(List<Address> addresses) async {
    _addresses = List<Address>.of(addresses);
  }
}

class SharedPreferencesAddressLocalStorage implements AddressLocalStorage {
  const SharedPreferencesAddressLocalStorage(this._prefs);

  static const key = 'kimchi_addresses_guest_v1';

  final SharedPreferences _prefs;

  @override
  Future<List<Address>> readAll() async {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return const <Address>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const <Address>[];
      final addresses = <Address>[];
      for (final entry in decoded) {
        if (entry is! Map<String, Object?>) continue;
        final address = _fromJson(entry);
        if (address != null) addresses.add(address);
      }
      return List.unmodifiable(addresses);
    } on Object {
      // JSON corrompu : on repart d'une liste vide, jamais d'un crash.
      return const <Address>[];
    }
  }

  @override
  Future<void> saveAll(List<Address> addresses) =>
      _prefs.setString(key, jsonEncode(addresses.map(_toJson).toList()));

  Map<String, Object?> _toJson(Address address) => <String, Object?>{
    'id': address.id,
    'label': address.label,
    'line': address.line,
    'zoneId': address.zoneId,
    'lat': address.lat,
    'lng': address.lng,
  };

  Address? _fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final label = json['label'];
    final line = json['line'];
    if (line is! String || line.trim().isEmpty) return null;
    final zoneId = json['zoneId'];
    return Address(
      id: id is String && id.isNotEmpty ? id : null,
      label: label is String ? label : '',
      line: line.trim(),
      zoneId: zoneId is String && zoneId.isNotEmpty ? zoneId : null,
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
    );
  }
}
