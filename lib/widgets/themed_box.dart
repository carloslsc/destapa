import 'dart:math';

import 'package:flutter/material.dart';

import '../palette.dart';
import 'backgrounds.dart';

/// Caja de texto de la pantalla de juego: fondo sólido y un marco con el
/// tema del fondo elegido (banderitas, azulejo, focos de feria, botonadura
/// de charro, flores...).
class ThemedBox extends StatelessWidget {
  const ThemedBox({
    super.key,
    required this.style,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(14, 12, 14, 12),
    this.radius = 16,
    this.width,
  });

  final GameBackdrop style;
  final Widget child;

  /// Espacio entre el marco y el contenido.
  final EdgeInsets padding;
  final double radius;
  final double? width;

  /// Ancho de la franja del marco.
  static double band(GameBackdrop style) => switch (style) {
        GameBackdrop.classic => 4,
        GameBackdrop.talavera => 8,
        GameBackdrop.mercado => 8,
        GameBackdrop.cempasuchil => 8,
        _ => 7,
      };

  /// Fondo sólido de la caja, del tono que pide el fondo (ver
  /// [GameBackdropInfo.darkTone]).
  static Color fill(BuildContext context, GameBackdrop style) =>
      switch (style) {
        GameBackdrop.mercado => const Color(0xFF22143A),
        GameBackdrop.lluvia => const Color(0xFF1D3B24),
        GameBackdrop.mariachi => const Color(0xFF1B0F26),
        GameBackdrop.agave => const Color(0xFF2B1840),
        GameBackdrop.cempasuchil => const Color(0xFF2E0F36),
        _ => Pal.card(context),
      };

  @override
  Widget build(BuildContext context) {
    final b = band(style);
    return CustomPaint(
      foregroundPainter: ThemedFramePainter(style, radius),
      child: Container(
        width: width,
        padding: padding + EdgeInsets.all(b),
        decoration: BoxDecoration(
          color: fill(context, style),
          borderRadius: BorderRadius.circular(radius),
          boxShadow: const [
            BoxShadow(
                color: Color(0x47000000), blurRadius: 8, offset: Offset(0, 3)),
          ],
        ),
        child: child,
      ),
    );
  }
}

/// Dibuja el marco de [ThemedBox] por dentro del borde redondeado.
class ThemedFramePainter extends CustomPainter {
  const ThemedFramePainter(this.style, this.radius);

  final GameBackdrop style;
  final double radius;

  static const _flags = [
    Color(0xFFFFD23F),
    Color(0xFF3FB950),
    Color(0xFF8E44AD),
    Color(0xFFFF8C1A),
    Color(0xFF00A6A6),
  ];
  static const _bulbs = [
    Color(0xFFFF4D4D),
    Color(0xFFFFD23F),
    Color(0xFF3FD17A),
    Color(0xFF4DA3FF),
    Color(0xFFFF5FD2),
    Color(0xFFFF9A3C),
  ];
  static const _gold = Color(0xFFF2C25B);

  @override
  void paint(Canvas c, Size size) {
    final b = ThemedBox.band(style);
    final outer =
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));
    final mid = outer.deflate(b / 2);
    final midPath = Path()..addRRect(mid);
    Paint band(Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = b
      ..color = color;
    Paint line(Color color, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..color = color;

    switch (style) {
      case GameBackdrop.classic:
        c.drawRRect(mid, band(Pal.clay));
        c.drawRRect(outer.deflate(b + 0.6),
            line(Pal.clayLight.withValues(alpha: 0.5), 1.2));

      case GameBackdrop.papelPicado:
        // Tiras de papel de colores con un agujerito picado en cada una.
        c.drawRRect(mid, band(const Color(0xFFE4007C)));
        _segments(midPath, 16, 2.5, (seg, i, center) {
          c.drawPath(seg, band(_flags[i % _flags.length])..strokeWidth = b - 2);
          c.drawCircle(center, 1.3, Paint()..color = const Color(0xFFE4007C));
        });

      case GameBackdrop.talavera:
        // Cenefa de azulejo: hueso con filetes, rombos y puntos cobalto.
        const cobalt = Color(0xFF1F3A93);
        const light = Color(0xFF4A6BC4);
        c.drawRRect(mid, band(const Color(0xFFF6F1E7)));
        c.drawRRect(outer.deflate(0.8), line(cobalt, 1.6));
        c.drawRRect(outer.deflate(b - 0.8), line(cobalt, 1.6));
        _along(midPath, 11, (p, a, i) {
          if (i.isEven) {
            c.save();
            c.translate(p.dx, p.dy);
            c.rotate(a);
            c.drawPath(
                Path()
                  ..moveTo(-3, 0)
                  ..lineTo(0, -2.4)
                  ..lineTo(3, 0)
                  ..lineTo(0, 2.4)
                  ..close(),
                Paint()..color = cobalt);
            c.restore();
          } else {
            c.drawCircle(p, 1.2, Paint()..color = light);
          }
        });

      case GameBackdrop.picor:
        // De amarillo maíz a rojo chile, con chispitas.
        c.drawRRect(
          mid,
          band(Colors.black)
            ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFF2C14E), Color(0xFFE8743B), Color(0xFFB3202A)],
            ).createShader(Offset.zero & size),
        );
        _along(midPath, 14, (p, a, i) {
          c.drawCircle(p, i.isEven ? 1.4 : 0.9,
              Paint()..color = const Color(0xE6FFF2C2));
        });

      case GameBackdrop.mercado:
        // Marquesina con focos de feria.
        c.drawRRect(mid, band(const Color(0xFF120822)));
        _along(midPath, 13, (p, a, i) {
          final color = _bulbs[i % _bulbs.length];
          c.drawCircle(
              p,
              4.5,
              Paint()
                ..color = color.withValues(alpha: 0.45)
                ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5));
          c.drawCircle(
              p, 2.2, Paint()..color = Color.lerp(color, Colors.white, 0.4)!);
        });

      case GameBackdrop.lluvia:
        // Ingredientes en fila: frijol, elote, aguacate y chile.
        const food = [
          Color(0xFF7A4A2A),
          Color(0xFFF2C14E),
          Color(0xFF8DB43C),
          Color(0xFFC62F3A),
        ];
        // Franja de petate, para que resalte sobre el fondo verde.
        c.drawRRect(mid, band(const Color(0xFFE2BD72)));
        c.drawRRect(outer.deflate(0.7), line(const Color(0xFF8A5A2B), 1.4));
        c.drawRRect(outer.deflate(b - 0.7), line(const Color(0xFF8A5A2B), 1.4));
        _along(midPath, 11, (p, a, i) {
          c.save();
          c.translate(p.dx, p.dy);
          c.rotate(a + (i.isEven ? 0.4 : -0.4));
          c.drawOval(
              Rect.fromCenter(center: Offset.zero, width: 4.2, height: 2.8),
              Paint()..color = food[i % food.length]);
          c.restore();
        });

      case GameBackdrop.mariachi:
        // Terciopelo negro de traje de charro con botonadura y galón.
        c.drawRRect(mid, band(const Color(0xFF0E0712)));
        c.drawRRect(outer.deflate(0.9), line(_gold, 1.2));
        c.drawRRect(
            outer.deflate(b - 0.6), line(_gold.withValues(alpha: 0.55), 0.8));
        _along(midPath, 9, (p, a, i) {
          c.drawCircle(p, 1.4, Paint()..color = _gold);
          c.drawCircle(p.translate(-0.4, -0.4), 0.5,
              Paint()..color = const Color(0xCCFFFFFF));
        });

      case GameBackdrop.agave:
        // Cielo de atardecer con la silueta de pencas de agave.
        c.drawRRect(
          mid,
          band(Colors.black)
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF5E2361), Color(0xFFB43E68), Color(0xFFEE7B4A)],
            ).createShader(Offset.zero & size),
        );
        c.drawRRect(outer.deflate(0.7), line(const Color(0xFFFFC16A), 1.4));
        final leaf = Paint()..color = const Color(0xFF173A44);
        _along(midPath, 10, (p, a, i) {
          c.save();
          c.translate(p.dx, p.dy);
          c.rotate(a);
          // La base va en la orilla de adentro y las puntas hacia afuera.
          final h = b - 1;
          for (final (dx, tip) in [(-2.0, -1.6), (2.0, 1.6), (0.0, 0.0)]) {
            c.drawPath(
                Path()
                  ..moveTo(dx - 1.6, b / 2)
                  ..lineTo(dx + tip, b / 2 - h * (tip == 0 ? 1 : 0.8))
                  ..lineTo(dx + 1.6, b / 2)
                  ..close(),
                leaf);
          }
          c.restore();
        });

      case GameBackdrop.cempasuchil:
        // Guirnalda de cempasúchil sobre hojas.
        c.drawRRect(mid, band(const Color(0xFF2F6B2A)));
        const shades = [
          (Color(0xFFE2620A), Color(0xFFFFA62E)),
          (Color(0xFFEE8A0C), Color(0xFFFFC94A)),
        ];
        _along(midPath, 8, (p, a, i) {
          final (out, inner) = shades[i % 2];
          c.drawCircle(p, 3.7, Paint()..color = out);
          for (var k = 0; k < 6; k++) {
            final t = k * pi / 3 + i;
            c.drawCircle(
                p + Offset(cos(t), sin(t)) * 2.1, 1.35, Paint()..color = inner);
          }
          c.drawCircle(p, 1.1, Paint()..color = const Color(0xFFC25400));
        });
    }
  }

  /// Llama a [draw] en puntos repartidos parejo sobre [path], cada
  /// [spacing] aproximadamente, con el ángulo de la tangente.
  void _along(Path path, double spacing,
      void Function(Offset p, double angle, int i) draw) {
    for (final m in path.computeMetrics()) {
      final n = max(1, (m.length / spacing).round());
      for (var i = 0; i < n; i++) {
        final t = m.getTangentForOffset(m.length * (i + 0.5) / n);
        if (t != null) draw(t.position, -t.angle, i);
      }
    }
  }

  /// Parte [path] en tramos iguales de unos [length], separados por [gap].
  void _segments(Path path, double length, double gap,
      void Function(Path seg, int i, Offset center) draw) {
    for (final m in path.computeMetrics()) {
      final n = max(1, (m.length / length).round());
      final step = m.length / n;
      for (var i = 0; i < n; i++) {
        final seg = m.extractPath(i * step + gap / 2, (i + 1) * step - gap / 2);
        final center = m.getTangentForOffset((i + 0.5) * step)!.position;
        draw(seg, i, center);
      }
    }
  }

  @override
  bool shouldRepaint(covariant ThemedFramePainter old) =>
      old.style != style || old.radius != radius;
}
