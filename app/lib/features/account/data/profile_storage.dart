import 'package:shared_preferences/shared_preferences.dart';

/// Nom d'affichage saisi depuis le profil. L'API n'expose pas encore de
/// `PATCH /users/me` : cette préférence reste strictement locale.
abstract interface class ProfileStorage {
  Future<String?> readName();
  Future<void> writeName(String name);
}

class InMemoryProfileStorage implements ProfileStorage {
  InMemoryProfileStorage([this._name]);

  String? _name;

  @override
  Future<String?> readName() async => _name;

  @override
  Future<void> writeName(String name) async => _name = name;
}

class SharedPreferencesProfileStorage implements ProfileStorage {
  const SharedPreferencesProfileStorage(this._prefs);

  static const key = 'kimchi_account_name';

  final SharedPreferences _prefs;

  @override
  Future<String?> readName() async {
    final value = _prefs.getString(key);
    if (value == null || value.trim().isEmpty) return null;
    return value.trim();
  }

  @override
  Future<void> writeName(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    await _prefs.setString(key, trimmed);
  }
}
