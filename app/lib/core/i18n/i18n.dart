import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart' show Locale;
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

/// i18n Kimchi — les catalogues (`assets/i18n/fr.json` et `en.json`) sont la
/// source de verite : aucune chaine codee en dur dans l'UI (BR-13).
///
/// Le francais reste la langue source ; l'anglais est une traduction complete.
/// Le changement de langue est pilote par [LocaleCubit] et persiste via
/// [LocaleStorage].
///
/// Usage : `t('client.home.title')` et `t('client.card.prep', {'min': 20})`.
class I18n {
  static const List<Locale> supportedLocales = [
    Locale('fr'),
    Locale('en'),
  ];

  static final Map<String, Map<String, dynamic>> _catalogs = {};
  static Locale _locale = const Locale('fr');
  static bool _loaded = false;

  static Locale get locale => _locale;
  static String get localeName => _locale.languageCode;

  static Future<void> load() async {
    if (_loaded) return;
    final raw = await Future.wait([
      rootBundle.loadString('assets/i18n/fr.json'),
      rootBundle.loadString('assets/i18n/en.json'),
    ]);
    _catalogs['fr'] = jsonDecode(raw[0]) as Map<String, dynamic>;
    _catalogs['en'] = jsonDecode(raw[1]) as Map<String, dynamic>;
    // Les formats de date localises (fr/en) sont disponibles avant le premier
    // build : aucun `DateFormat` ne doit lever au demarrage.
    await initializeDateFormatting();
    Intl.defaultLocale = _locale.languageCode;
    _loaded = true;
  }

  /// Applique une langue supportee. L'appelant (LocaleCubit) se charge de
  /// notifier l'arbre pour reconstruire `MaterialApp`.
  static void setLocale(Locale value) {
    final code = value.languageCode;
    if (!supportedLocales.any((locale) => locale.languageCode == code)) return;
    if (_locale.languageCode == code) return;
    _locale = Locale(code);
    Intl.defaultLocale = code;
  }

  /// Traduction par cle pointee, avec remplacement `{placeholder}`.
  /// Retombe sur la cle elle-meme si absente (echec visible en prototype).
  static String t(String key, [Map<String, Object>? params]) {
    final value =
        _lookup(_catalogs[localeName], key) ?? _lookup(_catalogs['fr'], key);
    if (value == null) return key;
    var out = value;
    params?.forEach((k, v) => out = out.replaceAll('{$k}', '$v'));
    return out;
  }

  static String? _lookup(Map<String, dynamic>? catalog, String key) {
    dynamic node = catalog;
    for (final part in key.split('.')) {
      if (node is! Map || !node.containsKey(part)) return null;
      final value = node[part];
      if (value is Map) {
        node = value;
        continue;
      }
      return value is String ? value : null;
    }
    return null;
  }
}

/// Acces global concis : `t('client.home.title')`.
String t(String key, [Map<String, Object>? params]) => I18n.t(key, params);
