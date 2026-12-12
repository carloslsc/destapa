import 'dart:math';

import 'package:flutter/material.dart';

/// Destello rojo al encontrar un chile: los bordes de la pantalla se ponen
/// rojos, toda la pantalla se tiñe de rojo un instante y vuelve a la
/// normalidad. [progress] va de 0 (inicio) a 1 (terminado).
class ChileFlash extends StatelessWidget {
  const ChileFlash({
    super.key,
    required this.progress,
    this.intensity = 1,
    this.color = const Color(0xFFE0182B),
  });

  /// Color del destello (rojo para el chile; dorado al completar una línea).
  final Color color;

  final double progress;

  /// Multiplicador de fuerza (menor con "reducir movimiento").
  final double intensity;

  @override
  Widget build(BuildContext context) {
    if (progress <= 0 || progress >= 1) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: _FlashPainter(progress, intensity, color),
      ),
    );
  }
}

class _FlashPainter extends CustomPainter {
  _FlashPainter(this.f, this.intensity, this._red);

  final double f;
  final double intensity;

  final Color _red;

  /// Sube rápido hasta [peak] y luego se desvanece suavemente.
  static double _pulse(double f, double peak, double power) {
    if (f < peak) return Curves.easeOut.transform(f / peak);
    return pow(1 - (f - peak) / (1 - peak), power).toDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Tinte de toda la pantalla: corto y suave.
    final tint = _pulse(f, 0.1, 2.2) * 0.32 * intensity;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = _red.withValues(alpha: tint),
    );

    // Bordes rojos: más intensos y tardan un poco más en irse.
    final edge = _pulse(f, 0.08, 1.4) * 0.85 * intensity;
    if (edge <= 0) return;
    final t = size.shortestSide * 0.24;
    final strong = _red.withValues(alpha: edge);
    final clear = _red.withValues(alpha: 0);

    void band(Rect r, Alignment from, Alignment to) {
      canvas.drawRect(
        r,
        Paint()
          ..shader =
              LinearGradient(begin: from, end: to, colors: [strong, clear])
                  .createShader(r),
      );
    }

    band(Rect.fromLTWH(0, 0, size.width, t), Alignment.topCenter,
        Alignment.bottomCenter);
    band(Rect.fromLTWH(0, size.height - t, size.width, t),
        Alignment.bottomCenter, Alignment.topCenter);
    band(Rect.fromLTWH(0, 0, t, size.height), Alignment.centerLeft,
        Alignment.centerRight);
    band(Rect.fromLTWH(size.width - t, 0, t, size.height),
        Alignment.centerRight, Alignment.centerLeft);
  }

  @override
  bool shouldRepaint(covariant _FlashPainter old) =>
      old.f != f || old.intensity != intensity || old._red != _red;
}
