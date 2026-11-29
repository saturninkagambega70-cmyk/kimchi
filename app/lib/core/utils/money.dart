import 'package:intl/intl.dart';

import '../i18n/i18n.dart';

/// formatXof — montants XOF entiers, localises via `intl`.
/// FR : 2 500 FCFA · EN : 2,500 FCFA.
/// Le separateur francais est normalise en espace insecable (U+00A0) pour
/// rester identique au contrat historique du web.
String formatXof(int amountXof) {
  final formatted = NumberFormat.decimalPattern(
    I18n.localeName,
  ).format(amountXof);
  return '${formatted.replaceAll('\u202F', '\u00A0')}\u00A0FCFA';
}
