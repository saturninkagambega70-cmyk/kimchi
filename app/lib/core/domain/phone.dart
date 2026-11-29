/// Telephone BF (s05) — portage de `lib/domain/phone.ts`.
/// Normalisation E.164 `+226XXXXXXXX` ; affichage masque du milieu.
const bfPrefix = '+226';

const kOtpCodeLength = 6;
const kOtpResendCooldownS = 60;

final _grouped = RegExp(r'^(\d{2})(\d{2})(\d{2})(\d{2})$');

/// Normalise une saisie vers E.164 (`+226XXXXXXXX`) ou null.
String? normalizePhone(String raw) {
  final digits = raw.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 8) return '$bfPrefix$digits';
  if (digits.length == 9 && digits.startsWith('0')) {
    return '$bfPrefix${digits.substring(1)}';
  }
  if (digits.length == 11 && digits.startsWith('226')) {
    return '$bfPrefix${digits.substring(3)}';
  }
  if (digits.length == 13 && digits.startsWith('00226')) {
    return '$bfPrefix${digits.substring(5)}';
  }
  return null;
}

/// Masque E.164 : `+226 70••••56`.
String maskPhone(String e164) {
  final national = e164.startsWith(bfPrefix)
      ? e164.substring(bfPrefix.length)
      : e164;
  final m = _grouped.firstMatch(national);
  if (m == null) return e164;
  return '$bfPrefix ${m[1]}••••${m[4]}';
}
