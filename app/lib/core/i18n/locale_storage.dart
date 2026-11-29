import 'package:shared_preferences/shared_preferences.dart';

/// Persistance de la langue choisie. Le contrat reste pur Dart pour les tests
/// et la couche UI ne depend jamais directement de SharedPreferences.
abstract interface class LocaleStorage {
  Future<String?> read();
  Future<void> write(String languageCode);
}

class SharedPreferencesLocaleStorage implements LocaleStorage {
  const SharedPreferencesLocaleStorage(this._prefs);

  static const _key = 'kimchi.locale';

  final SharedPreferences _prefs;

  @override
  Future<String?> read() async => _prefs.getString(_key);

  @override
  Future<void> write(String languageCode) async {
    await _prefs.setString(_key, languageCode);
  }
}

/// Fallback memoire : tests, ou SharedPreferences indisponible.
class InMemoryLocaleStorage implements LocaleStorage {
  InMemoryLocaleStorage([this._languageCode]);

  String? _languageCode;

  @override
  Future<String?> read() async => _languageCode;

  @override
  Future<void> write(String languageCode) async {
    _languageCode = languageCode;
  }
}
