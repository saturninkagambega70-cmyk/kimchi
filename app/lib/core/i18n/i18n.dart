import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// i18n Kimchi — le catalogue FR (`assets/i18n/fr.json`) est la source de verite,
/// copie tel quel depuis `kimchi-client-web/src/i18n/fr.json` (BR-13 : le
/// francais est la langue source ; aucune chaine codee en dur dans l'UI).
///
/// Usage : `t('client.home.title')` et `t('client.card.prep', {'min': 20})`.
class I18n {
  static late final Map<String, dynamic> _fr;
  static bool _loaded = false;

  static Future<void> load() async {
    if (_loaded) return;
    final raw = await rootBundle.loadString('assets/i18n/fr.json');
    _fr = jsonDecode(raw) as Map<String, dynamic>;
    _loaded = true;
  }

  /// Traduction par cle pointee, avec remplacement `{placeholder}`.
  /// Retombe sur la cle elle-meme si absente (echec visible en prototype).
  static String t(String key, [Map<String, Object>? params]) {
    dynamic node = _fr;
    for (final part in key.split('.')) {
      if (node is! Map || !node.containsKey(part)) return key;
      final value = node[part];
      if (value is Map) {
        node = value;
        continue;
      }
      if (value is String) {
        var out = value;
        params?.forEach((k, v) => out = out.replaceAll('{$k}', '$v'));
        return out;
      }
      return key;
    }
    return key;
  }
}

/// Acces global concis : `t('client.home.title')`.
String t(String key, [Map<String, Object>? params]) => I18n.t(key, params);
