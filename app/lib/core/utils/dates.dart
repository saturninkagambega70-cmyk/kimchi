import 'package:intl/intl.dart';

import '../i18n/i18n.dart';

/// Formats de date/heure localises (FR/EN) — un seul endroit pour eviter les
/// chaines `jj/mm/aaaa` codees en dur dans les ecrans.
String formatMonthDay(DateTime at) =>
    DateFormat.MMMd(I18n.localeName).format(at.toLocal());

String formatDay(DateTime at) =>
    DateFormat.yMd(I18n.localeName).format(at.toLocal());

String formatTime(DateTime at) =>
    DateFormat.jm(I18n.localeName).format(at.toLocal());

String formatDateTime(DateTime at) =>
    DateFormat.yMMMd(I18n.localeName).add_jm().format(at.toLocal());

/// Nombre decimal localise : 4,2 en FR · 4.2 en EN.
String formatDecimal(num value, {int decimalDigits = 1}) =>
    NumberFormat.decimalPatternDigits(
      locale: I18n.localeName,
      decimalDigits: decimalDigits,
    ).format(value);
