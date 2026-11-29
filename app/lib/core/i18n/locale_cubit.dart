import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_bloc/flutter_bloc.dart';

import 'i18n.dart';
import 'locale_storage.dart';

/// Langue courante de l'app (FR par defaut). La preference est relue au
/// demarrage puis persistee a chaque changement ; `MaterialApp` ecoute ce
/// cubit pour reconstruire tout l'arbre avec la nouvelle langue.
class LocaleCubit extends Cubit<Locale> {
  LocaleCubit({
    required this.storage,
    Locale initial = const Locale('fr'),
  }) : super(_supported(initial) ?? const Locale('fr'));

  final LocaleStorage storage;

  static Locale? _supported(Locale locale) {
    for (final candidate in I18n.supportedLocales) {
      if (candidate.languageCode == locale.languageCode) return candidate;
    }
    return null;
  }

  /// Relit la preference persistee. Une valeur inconnue est ignoree : on garde
  /// le francais plutot que de casser le demarrage.
  Future<void> load() async {
    final code = await storage.read();
    if (code == null) return;
    final locale = _supported(Locale(code));
    if (locale == null) return;
    _apply(locale);
  }

  Future<void> setLocale(Locale locale) async {
    final supported = _supported(locale);
    if (supported == null) return;
    _apply(supported);
    await storage.write(supported.languageCode);
  }

  void _apply(Locale locale) {
    I18n.setLocale(locale);
    if (state.languageCode != locale.languageCode) emit(locale);
  }
}
