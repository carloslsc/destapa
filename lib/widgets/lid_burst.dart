import 'dart:math';

import 'package:flutter/material.dart';

import '../palette.dart';
import 'food_painters.dart';

/// Tapa que sale volando al destapar una olla: una pequeña explosión en la
/// olla y la tapa sale disparada girando, con grosor, asa en relieve y su
/// sombra sobre el tablero; cae y se desvanece. Se dibuja en el Overlay para
/// poder volar sobre todo el tablero.
class LidBurst extends StatelessWidget {
  const LidBurst({
    super.key,
    required this.animation,
    required this.origin,
    required this.size,
    required this.dir,
    required this.color,
  });

  final Animation<double> animation;

  /// Esquina superior izquierda de la olla, en coordenadas del Overlay.
  final Offset origin;
  final Size size;

  /// Hacia qué lado sale la tapa: 1 derecha, -1 izquierda.
  final double dir;

  /// Color de las chispas (el del ingrediente, o rojo para el chile).
  final Color color;

  @override
  Widget build(BuildContext context) {
    final s = size.shortestSide;
    final box = s * 7;
    final center = origin + size.center(Offset.zero);
    return Positioned(
      left: center.dx - box / 2,
      top: center.dy - box / 2,
      width: box,
      height: box,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: animation,
          builder: (context, _) {
            final t = animation.value;

            // Tiro parabólico: sube casi dos ollas (su punto más alto llega a
            // ~45 % del tiempo) y cae por debajo de la olla.
            final x = dir * s * 1.4 * t;
            final y = s * (-8.0 * t + 9.0 * t * t);
            final spin = dir * 2.4 * pi * t;
            // Una vuelta completa: cara pintada, cara de abajo y otra vez la
            // pintada al caer.
            final tumble = 2 * pi * t;
            final lift = sin(pi * min(t / 0.85, 1.0)); // "altura" aparente
            final scale = 1 + 0.4 * lift;
            final opacity =
                (t < 0.65 ? 1.0 : 1 - (t - 0.65) / 0.35).clamp(0.0, 1.0);

            // Sombra sobre el tablero: más lejos, chica y tenue cuanto más
            // alta va la tapa.
            final shadowSize = s * lidRadiusFactor * (1.0 - 0.35 * lift);
            final shadow = Transform.translate(
              offset: Offset(x + s * 0.4 * lift, y + s * 0.8 * lift),
              child: Container(
                width: shadowSize,
                height: shadowSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [
                    Colors.black.withValues(alpha: 0.45 * (1 - 0.4 * lift)),
                    Colors.black.withValues(alpha: 0),
                  ]),
                ),
              ),
            );

            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(painter: _BurstPainter(t, s, color)),
                ),
                Center(
                  child: Opacity(
                    opacity: opacity,
                    child: Stack(
                      alignment: Alignment.center,
                      clipBehavior: Clip.none,
                      children: [
                        shadow,
                        Transform.translate(
                          offset: Offset(x, y),
                          child: Lid3D(
                            size: size,
                            spin: spin,
                            tumble: tumble,
                            scale: scale,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Tapa en 3D armada por capas a distintas profundidades: asa en relieve,
/// cara pintada, canto de barro y cara de abajo sin pintar. Las capas se
/// dibujan de la más lejana a la más cercana según qué lado mira a la
/// cámara, y la luz oscurece la cara cuanto más de canto queda.
class Lid3D extends StatelessWidget {
  const Lid3D({
    super.key,
    required this.size,
    required this.spin,
    required this.tumble,
    required this.scale,
  });

  final Size size;
  final double spin;
  final double tumble;
  final double scale;

  static const _edgeLayers = 6;

  @override
  Widget build(BuildContext context) {
    final r = size.shortestSide / 2;
    final thickness = r * 0.2;
    final facing = cos(tumble); // > 0: se ve la cara pintada
    final shade = 1 - facing.abs();

    // Profundidad local: z negativo queda hacia la cámara.
    Matrix4 at(double z) => Matrix4.identity()
      ..setEntry(3, 2, 0.002)
      ..rotateZ(spin)
      ..rotateX(tumble)
      ..scaleByDouble(scale, scale, scale, 1)
      ..translateByDouble(0, 0, z, 1);

    final layers = <(double, CustomPainter)>[
      (thickness + 0.5, LidUndersidePainter(shade: shade)),
      for (var k = _edgeLayers; k >= 1; k--)
        (
          thickness * k / _edgeLayers,
          LidEdgePainter(Color.lerp(const Color(0xFF8E3B1C),
              const Color(0xFF4A1C0C), k / _edgeLayers)!),
        ),
      (0, LidPainter(pot: false, handle: false, shade: shade)),
      // Asa sólida y pegada a la tapa: varias capas muy juntas.
      for (var k = 1; k <= 4; k++) (-r * 0.03 * k, HandlePainter(dim: k < 4)),
    ];
    final ordered = facing >= 0 ? layers : layers.reversed.toList();

    return SizedBox.fromSize(
      size: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final (z, painter) in ordered)
            Positioned.fill(
              child: Transform(
                alignment: Alignment.center,
                transform: at(z),
                child: CustomPaint(painter: painter),
              ),
            ),
        ],
      ),
    );
  }
}

/// Explosión al destapar: destello, onda expansiva y chispas.
class _BurstPainter extends CustomPainter {
  _BurstPainter(this.t, this.s, this.color);

  final double t;
  final double s;
  final Color color;

  static const _count = 12;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);

    // Destello blanco inicial.
    if (t < 0.15) {
      final p = t / 0.15;
      canvas.drawCircle(
        c,
        s * (0.35 + 0.25 * p),
        Paint()..color = Colors.white.withValues(alpha: 0.65 * (1 - p)),
      );
    }

    // Onda expansiva.
    if (t < 0.45) {
      final p = Curves.easeOut.transform(t / 0.45);
      canvas.drawCircle(
        c,
        s * (0.45 + 0.75 * p),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.08 * (1 - p)
          ..color = Pal.cream.withValues(alpha: 1 - p),
      );
    }

    // Chispas que salen en todas direcciones.
    if (t < 0.55) {
      final p = t / 0.55;
      final e = Curves.easeOutCubic.transform(p);
      final colors = [Pal.marigold, Pal.cream, color];
      for (var k = 0; k < _count; k++) {
        // Ángulo y alcance ligeramente irregulares, pero fijos por chispa.
        final a = k * 2 * pi / _count + sin(k * 12.9898) * 0.25;
        final reach = 0.75 + 0.3 * ((k * 7) % 5) / 4;
        final d = s * (0.35 + reach * e);
        final r = s * 0.075 * (1 - p);
        if (r <= 0) continue;
        canvas.drawCircle(
          c + Offset(cos(a), sin(a)) * d,
          r,
          Paint()..color = colors[k % colors.length],
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BurstPainter old) =>
      old.t != t || old.s != s || old.color != color;
}
