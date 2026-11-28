/// formatXof — porte tel quel de `kimchi-client-web/src/lib/domain/restaurant.ts`.
/// Entiers XOF uniquement, espace insecable comme separateur de milliers.
/// 0 -> "0 FCFA" · 2500 -> "2 500 FCFA" · 1250000 -> "1 250 000 FCFA".
String formatXof(int amountXof) {
  final sign = amountXof < 0 ? '-' : '';
  final digits = amountXof.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    buffer.write(digits[i]);
    final remaining = digits.length - i - 1;
    if (remaining > 0 && remaining % 3 == 0) buffer.write('\u00A0');
  }
  return '$sign${buffer.toString()}\u00A0FCFA';
}
