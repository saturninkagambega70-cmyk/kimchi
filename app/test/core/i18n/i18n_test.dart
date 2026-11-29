import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:kimchi_client/core/i18n/i18n.dart';
import 'package:kimchi_client/core/i18n/locale_cubit.dart';
import 'package:kimchi_client/core/i18n/locale_storage.dart';
import 'package:kimchi_client/core/utils/dates.dart';
import 'package:kimchi_client/core/utils/money.dart';

Map<String, String> _leaves(Map<String, dynamic> node, [String prefix = '']) {
  final out = <String, String>{};
  for (final entry in node.entries) {
    final key = prefix.isEmpty ? entry.key : '$prefix.${entry.key}';
    final value = entry.value;
    if (value is Map<String, dynamic>) {
      out.addAll(_leaves(value, key));
    } else if (value is String) {
      out[key] = value;
    }
  }
  return out;
}

Set<String> _placeholders(String value) =>
    RegExp(r'\{([a-zA-Z0-9_]+)\}').allMatches(value).map((m) => m[1]!).toSet();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await I18n.load();
  });

  tearDown(() {
    I18n.setLocale(const Locale('fr'));
  });

  test('en.json est une traduction complete de fr.json', () async {
    final fr =
        jsonDecode(await rootBundle.loadString('assets/i18n/fr.json'))
            as Map<String, dynamic>;
    final en =
        jsonDecode(await rootBundle.loadString('assets/i18n/en.json'))
            as Map<String, dynamic>;

    final frLeaves = _leaves(fr);
    final enLeaves = _leaves(en);

    expect(enLeaves.keys.toSet(), frLeaves.keys.toSet());
    for (final key in frLeaves.keys) {
      expect(
        _placeholders(enLeaves[key]!),
        _placeholders(frLeaves[key]!),
        reason: 'placeholders differents pour $key',
      );
      expect(
        enLeaves[key]!.trim(),
        isNotEmpty,
        reason: 'traduction vide: $key',
      );
    }
  });

  test('switch runtime FR/EN + formats intl', () {
    expect(t('account.currentLanguage'), 'Français');
    expect(formatXof(2500), '2\u00A0500\u00A0FCFA');
    expect(formatDay(DateTime(2026, 11, 29)), '29/11/2026');

    I18n.setLocale(const Locale('en'));

    expect(t('account.currentLanguage'), 'English');
    expect(t('client.home.title'), 'What are you eating today?');
    expect(formatXof(2500), '2,500\u00A0FCFA');
    expect(formatDay(DateTime(2026, 11, 29)), '11/29/2026');
    expect(formatMonthDay(DateTime(2026, 11, 29)), 'Nov 29');
  });

  test('LocaleCubit persiste et restaure la langue', () async {
    final storage = InMemoryLocaleStorage();
    final cubit = LocaleCubit(storage: storage);
    addTearDown(cubit.close);

    await cubit.setLocale(const Locale('en'));
    expect(cubit.state.languageCode, 'en');
    expect(I18n.localeName, 'en');
    expect(await storage.read(), 'en');

    final restored = LocaleCubit(storage: storage);
    addTearDown(restored.close);
    await restored.load();
    expect(restored.state.languageCode, 'en');
    expect(I18n.localeName, 'en');
  });

  test('LocaleCubit ignore une langue non supportee', () async {
    final cubit = LocaleCubit(storage: InMemoryLocaleStorage());
    addTearDown(cubit.close);

    await cubit.setLocale(const Locale('de'));
    expect(cubit.state.languageCode, 'fr');
    expect(I18n.localeName, 'fr');
  });
}
