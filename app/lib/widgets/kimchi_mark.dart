import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Marque Kimchi — portage du SVG `components/kimchi/logo.tsx` : tuile arrondie
/// (Kimchi Primary) portant un bol fumant. Peint vectoriellement, net a toutes
/// les tailles, sans asset.
class KimchiMark extends StatelessWidget {
  const KimchiMark({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _KimchiMarkPainter(),
    );
  }
}

/// Logo avec wordmark « Kimchi. » (point en primary), comme le web.
class KimchiLogo extends StatelessWidget {
  const KimchiLogo({super.key, this.size = 40, this.wordmark = true});

  final double size;
  final bool wordmark;

  @override
  Widget build(BuildContext context) {
    final mark = KimchiMark(size: size);
    if (!wordmark) return mark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        const SizedBox(width: 10),
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'Kimchi'),
              TextSpan(
                text: '.',
                style: TextStyle(color: KimchiColors.primary),
              ),
            ],
          ),
          style: TextStyle(
            fontSize: size * 0.6,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
            color: KimchiColors.ink,
          ),
        ),
      ],
    );
  }
}

class _KimchiMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 48;
    canvas.scale(scale, scale);

    // Tuile arrondie (rx 14).
    final tile = Paint()..color = KimchiColors.primary;
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 48, 48), const Radius.circular(14)),
      tile,
    );

    final ivory = Paint()
      ..color = KimchiColors.ivory
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    // Trois volutes de vapeur.
    for (final dx in [19.0, 24.5, 30.0]) {
      final path = Path()
        ..moveTo(dx, 10.5)
        ..relativeCubicTo(-1.2, 1.6, -1.2, 3.2, 0, 4.8);
      canvas.drawPath(path, ivory);
    }

    // Bol.
    final bowl = Path()
      ..moveTo(12, 22)
      ..lineTo(36, 22)
      ..relativeCubicTo(0, 6.1, -4.4, 11, -10.4, 11.9)
      ..lineTo(25.6, 37)
      ..lineTo(22.4, 37)
      ..lineTo(22.4, 33.9)
      ..relativeCubicTo(-6, -0.8, -10.4, -5.8, -10.4, -11.9)
      ..close();
    canvas.drawPath(
      bowl,
      Paint()..color = KimchiColors.ivory,
    );

    // Louche d'accent (F4A340).
    final scoop = Path()
      ..moveTo(12, 22)
      ..lineTo(36, 22)
      ..relativeCubicTo(0, 1.5, -0.3, 2.9, -0.9, 4.2)
      ..lineTo(12.9, 26.2)
      ..relativeCubicTo(-0.6, -1.3, -0.9, -2.7, -0.9, -4.2)
      ..close();
    canvas.drawPath(scoop, Paint()..color = KimchiColors.accent);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
