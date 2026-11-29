import 'package:shared_preferences/shared_preferences.dart';

/// Stockage local du flag d'onboarding et de la zone choisie. Pur contrat :
/// aucune Logique métier, aucun Flutter widget. Les tests utilisent
/// [InMemoryOnboardingStorage] (aucun plugin natif).
abstract interface class OnboardingStorage {
  static const keyOnboarded = 'kimchi_onboarded';
  static const keyZoneId = 'kimchi_zone_id';
  static const defaultZoneId = 'ouaga-2000';

  Future<bool> readOnboarded();
  Future<String> readZoneId();
  Future<void> writeOnboarded(bool value);
  Future<void> writeZoneId(String value);
}

class InMemoryOnboardingStorage implements OnboardingStorage {
  InMemoryOnboardingStorage({
    this.onboarded = false,
    this.zoneId = OnboardingStorage.defaultZoneId,
  });

  bool onboarded;
  String zoneId;

  @override
  Future<bool> readOnboarded() async => onboarded;

  @override
  Future<String> readZoneId() async => zoneId;

  @override
  Future<void> writeOnboarded(bool value) async => onboarded = value;

  @override
  Future<void> writeZoneId(String value) async => zoneId = value;
}

class SharedPreferencesOnboardingStorage implements OnboardingStorage {
  const SharedPreferencesOnboardingStorage(this._prefs);

  final SharedPreferences _prefs;

  @override
  Future<bool> readOnboarded() async =>
      _prefs.getBool(OnboardingStorage.keyOnboarded) ?? false;

  @override
  Future<String> readZoneId() async =>
      _prefs.getString(OnboardingStorage.keyZoneId) ??
      OnboardingStorage.defaultZoneId;

  @override
  Future<void> writeOnboarded(bool value) async =>
      _prefs.setBool(OnboardingStorage.keyOnboarded, value);

  @override
  Future<void> writeZoneId(String value) async =>
      _prefs.setString(OnboardingStorage.keyZoneId, value);
}
