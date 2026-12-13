import 'dart:math';

import 'package:flutter/material.dart';

import '../palette.dart';

/// Celebración al completar una fila o columna.
///
/// La línea se enmarca en dorado (latiendo), una ráfaga de luz con estela la
/// recorre hasta su pista, cada olla destella y salta al paso de la luz, la
/// pista da un gran salto y suelta confeti de papel picado, y aparece el
/// letrero "¡Fila completa!" o "¡Columna completa!".
///
/// En un tablero de n × n, las líneas se numeran 0 a n-1 (filas) y n a
/// 2n-1 (columnas). En la cuadrícula de (n+1) × (n+1), la posición n de cada
/// línea es su pista.

/// Duración total de la celebración.
const lineCelebrationDuration = Duration(milliseconds: 1500);

/// Tiempo de la celebración con una breve espera inicial, para que primero
/// se vea el ingrediente destapado.
double _local(double t) => ((t - 0.07) / 0.93).clamp(0.0, 1.0);

/// Momento (0-1) en que la luz pasa por la posición [k] de una línea de
/// [n] ollas: siempre llega a la pista al mismo tiempo.
double _passAt(int k, int n) => 0.04 + k * 0.35 / n;

/// Momento en que la luz llega a la pista (salto, confeti y letrero).
const double _hintAt = 0.39;

/// Fracción del tiempo total en que la pista da su gran salto (para
/// sincronizar la segunda vibración).
const double lineCelebrationHintTime = 0.07 + _hintAt * 0.93;

/// Pseudoaleatorio fijo en [0, 1) para la pieza [k] y la semilla [seed].
double _rand(int k, int seed) {
  final v = sin(k * 12.9898 + seed * 78.233) * 43758.5453;
  return v - v.floorToDouble();
}

/// Posición (0 a n) de la celda [r], [c] dentro de [line], o null si no
/// está.
int? _positionInLine(int line, int r, int c, int n) {
  if (line < n) return r == line ? c : null;
  return c == line - n ? r : null;
}

/// Escala del salto de la celda [r], [c] para una celebración de [line] en
/// el instante [t] (0-1).
double linePopScale(int line, double t, int r, int c, int n) {
  final k = _positionInLine(line, r, c, n);
  if (k == null) return 1;
  final hint = k == n;
  final p = (_local(t) - _passAt(k, n)) / (hint ? 0.4 : 0.24);
  if (p <= 0 || p >= 1) return 1;
  if (!hint) return 1 + 0.2 * sin(pi * p);
  // La pista crece mucho, rebota y se asienta.
  return 1 + 0.4 * sin(pi * p) * (1 - 0.5 * p) + 0.08 * sin(3 * pi * p) * p;
}

/// Dibuja todas las celebraciones activas sobre la cuadrícula del tablero.
class LineCelebrationPainter extends CustomPainter {
  LineCelebrationPainter({
    required this.active,
    required this.cell,
    required this.gap,
    required this.labelStyle,
    this.reduced = false,
    this.lineLength = 5,
  });

  /// Celebraciones activas: (línea, progreso 0-1).
  final List<(int, double)> active;
  final double cell;
  final double gap;

  /// Estilo base del letrero (fuente y tamaño).
  final TextStyle labelStyle;

  /// Con "reducir movimiento" solo se dibujan el marco y el letrero.
  final bool reduced;

  /// Lado del tablero (ollas por línea).
  final int lineLength;

  static const _confettiColors = [
    Color(0xFFE4407B), // rosa mexicano
    Color(0xFF1FA7A0), // turquesa
    Color(0xFFF2C230), // amarillo
    Color(0xFF3FA34D), // verde
    Color(0xFFF28C28), // naranja
    Color(0xFF8E5CC9), // morado
  ];

  Rect _cellRect(int r, int c) =>
      Rect.fromLTWH(c * (cell + gap), r * (cell + gap), cell, cell);

  Rect _posRect(int line, int k) =>
      line < lineLength ? _cellRect(line, k) : _cellRect(k, line - lineLength);

  @override
  void paint(Canvas canvas, Size size) {
    // Primero los efectos de todas las líneas y al final los letreros, para
    // que ningún efecto tape un letrero.
    for (final (line, t) in active) {
      _paintEffects(canvas, line, _local(t));
    }
    for (final (line, t) in active) {
      _paintLabel(canvas, size, line, _local(t));
    }
  }

  void _paintEffects(Canvas canvas, int line, double u) {
    if (u <= 0 || u >= 1) return;
    final first = _posRect(line, 0);
    final last = _posRect(line, lineLength);
    final band = RRect.fromRectAndRadius(
      first.expandToInclude(last).inflate(gap * 0.7),
      Radius.circular(cell * 0.34),
    );

    // Marco dorado que late: aparece rápido y se apaga despacio.
    final env = u < 0.08 ? u / 0.08 : max(0.0, 1 - (u - 0.08) / 0.88);
    final a = env * (0.75 + 0.25 * cos(u * 4 * pi));
    canvas.drawRRect(
        band, Paint()..color = Pal.marigold.withValues(alpha: 0.2 * a));
    canvas.drawRRect(
      band,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..color = Pal.marigold.withValues(alpha: 0.9 * a)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
    canvas.drawRRect(
      band,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = const Color(0xFFFFD45C).withValues(alpha: a),
    );
    if (reduced) return;

    // Ráfaga de luz con estela que recorre la línea hasta la pista.
    final s = (u - 0.02) / 0.42;
    if (s > 0 && s < 1.15) {
      final horizontal = line < lineLength;
      canvas.save();
      canvas.clipRRect(band);
      for (var trail = 3; trail >= 0; trail--) {
        final st = (s - trail * 0.06).clamp(0.0, 1.0);
        final e = Curves.easeInOut.transform(st);
        final center = Offset.lerp(first.center, last.center, e)!;
        final fade = sin(pi * min(st, 1.0)) * (1 - trail * 0.22);
        final w = cell * (1.6 - trail * 0.2);
        final glow = Rect.fromCenter(
          center: center,
          width: horizontal ? w : cell * 1.2,
          height: horizontal ? cell * 1.2 : w,
        );
        canvas.drawOval(
          glow,
          Paint()
            ..shader = RadialGradient(colors: [
              Colors.white.withValues(alpha: 0.85 * fade),
              Colors.white.withValues(alpha: 0),
            ]).createShader(glow),
        );
      }
      canvas.restore();
    }

    // En cada olla: destello, onda y chispas al paso de la luz.
    const sparks = [Pal.marigold, Colors.white, Pal.cream];
    for (var k = 0; k <= lineLength; k++) {
      final p = (u - _passAt(k, lineLength)) / 0.3;
      if (p <= 0 || p >= 1) continue;
      final c = _posRect(line, k).center;
      final big = k == lineLength ? 1.5 : 1.0;
      canvas.drawCircle(
        c,
        cell * 0.5 * big,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.6 * max(0.0, 1 - p * 2)),
      );
      canvas.drawCircle(
        c,
        cell * (0.4 + 0.4 * p) * big,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * 0.07 * (1 - p)
          ..color = const Color(0xFFFFE08A).withValues(alpha: 1 - p),
      );
      final e = Curves.easeOutCubic.transform(p);
      final n = k == 5 ? 14 : 9;
      for (var j = 0; j < n; j++) {
        final ang = j * 2 * pi / n + k * 0.7;
        canvas.drawCircle(
          c + Offset(cos(ang), sin(ang)) * (cell * (0.3 + 0.6 * e) * big),
          cell * 0.08 * (1 - p),
          Paint()..color = sparks[j % sparks.length],
        );
      }
    }

    // Confeti de papel picado que sale de la pista con gravedad.
    final p = (u - _hintAt) / (1 - _hintAt);
    if (p > 0 && p < 1) {
      final origin = last.center;
      final e = Curves.easeOutCubic.transform(p);
      final alpha = p > 0.7 ? 1 - (p - 0.7) / 0.3 : 1.0;
      for (var k = 0; k < 28; k++) {
        final ang = -pi / 2 + (_rand(k, line) - 0.5) * pi * 1.7;
        final speed = cell * (1.5 + 1.8 * _rand(k, line + 11));
        final pos = origin +
            Offset(cos(ang), sin(ang)) * speed * e +
            Offset(0, cell * 2.6 * p * p);
        canvas.save();
        canvas.translate(pos.dx, pos.dy);
        canvas.rotate((_rand(k, line + 23) - 0.5) * pi * 8 * p);
        // El papel "aletea": se adelgaza y ensancha al girar.
        canvas.scale(max(0.2, cos(p * pi * 6 + k).abs()), 1);
        canvas.drawRect(
          Rect.fromCenter(
              center: Offset.zero, width: cell * 0.17, height: cell * 0.1),
          Paint()
            ..color = _confettiColors[k % _confettiColors.length]
                .withValues(alpha: alpha),
        );
        canvas.restore();
      }
    }
  }

  void _paintLabel(Canvas canvas, Size size, int line, double u) {
    final p = (u - _hintAt + 0.03) / 0.62;
    if (p <= 0 || p >= 1) return;
    final text = line < lineLength ? '¡Fila completa!' : '¡Columna completa!';

    // Entra de golpe (crece de más y se asienta), sube un poco y se va.
    final scale = reduced
        ? 1.0
        : p < 0.2
            ? 0.3 + 0.9 * Curves.easeOut.transform(p / 0.2)
            : p < 0.35
                ? 1.2 - 0.2 * ((p - 0.2) / 0.15)
                : 1.0;
    final rise = reduced ? 0.0 : -cell * 0.45 * Curves.easeOut.transform(p);
    final alpha = p > 0.75 ? 1 - (p - 0.75) / 0.25 : 1.0;

    TextPainter build(TextStyle style) => TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: TextDirection.ltr,
        )..layout();
    final stroke = build(labelStyle.copyWith(
      foreground: Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF3B2314).withValues(alpha: alpha),
    ));
    final fill = build(labelStyle.copyWith(
      color: const Color(0xFFFFC93C).withValues(alpha: alpha),
    ));

    // Centrado sobre la línea, sin salirse del tablero.
    final band = _posRect(line, 0).expandToInclude(_posRect(line, lineLength));
    final w = fill.width * scale;
    final cx = w >= size.width
        ? size.width / 2
        : band.center.dx.clamp(w / 2, size.width - w / 2).toDouble();
    final cy = band.center.dy + rise;

    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(-0.06);
    canvas.scale(scale);
    final o = Offset(-fill.width / 2, -fill.height / 2);
    stroke.paint(canvas, o);
    fill.paint(canvas, o);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant LineCelebrationPainter old) => true;
}
