import 'dart:math';

import 'package:flutter/material.dart';

import '../palette.dart';

/// Base para los dibujos hechos en una caja de 64 x 64, escalada y centrada
/// en el espacio disponible.
abstract class Box64Painter extends CustomPainter {
  const Box64Painter();

  void paint64(Canvas canvas);

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.shortestSide / 64;
    canvas.save();
    canvas.translate((size.width - 64 * k) / 2, (size.height - 64 * k) / 2);
    canvas.scale(k);
    paint64(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

Paint _stroke(Color color, double width) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeJoin = StrokeJoin.round
  ..strokeCap = StrokeCap.round
  ..color = color;

/// Dibujo del ingrediente de cada valor: 0 chile, 1 frijol, 2 elote,
/// 3 aguacate.
/// Con [face], el ingrediente lleva ojos y boca (solo en las ollas
/// destapadas; en notas, pistas y menús va sin cara).
///
/// [look] es hacia dónde mira el personaje en pantalla (largo 0 a 1: 0 mira
/// al frente, 1 mira de lleno en esa dirección).
///
/// [motion] anima al personaje: parpadeo, saludo o baile.
CustomPainter foodPainter(int value,
    {Color? chileOutline,
    bool face = false,
    Offset look = Offset.zero,
    Motion motion = Motion.still}) {
  switch (value) {
    case 0:
      return ChilePainter(
          outline: chileOutline ?? ChilePainter.defaultOutline,
          face: face,
          look: look,
          motion: motion);
    case 1:
      return BeanPainter(face: face, look: look, motion: motion);
    case 2:
      return CornPainter(face: face, look: look, motion: motion);
    default:
      return AvocadoPainter(face: face, look: look, motion: motion);
  }
}

/// Animaciones de un personaje: parpadeo, saludo con la mano y baile.
@immutable
class Motion {
  const Motion({this.blink = 0, this.wave = 0, this.dance = 0});

  /// Párpados: 0 abiertos, 1 cerrados.
  final double blink;

  /// Avance del saludo con la mano derecha (0 = quieto; de 0 a 1 mientras
  /// saluda).
  final double wave;

  /// Avance del baile (0 = quieto; de 0 a 1 mientras baila).
  final double dance;

  static const still = Motion();

  /// Entrada y salida suaves de un movimiento con avance [t].
  static double _env(double t) {
    if (t <= 0 || t >= 1) return 0;
    final e = (min(t, 1 - t) / 0.18).clamp(0.0, 1.0);
    return Curves.easeInOut.transform(e);
  }

  /// Cuánto se levanta el brazo del lado [side] (-1 izquierda, 1 derecha),
  /// de 0 a 1, y cuánto se mece (radianes).
  (double, double) arm(double side) {
    if (wave > 0 && wave < 1) {
      if (side < 0) return (0, 0);
      final e = _env(wave);
      return (e, 0.4 * sin(wave * 2 * pi * 3) * e); // tres saludos
    }
    if (dance > 0 && dance < 1) {
      // Los brazos suben por turnos, al ritmo del vaivén del cuerpo.
      final e = _env(dance);
      final s = sin(dance * 2 * pi * 2 + (side > 0 ? 0 : pi));
      return (e * (0.5 + 0.5 * s), 0.25 * s * e);
    }
    return (0, 0);
  }

  /// Vaivén (radianes) y brinco (unidades de la caja de 64) del baile.
  (double, double) get sway {
    if (dance <= 0 || dance >= 1) return (0, 0);
    final e = _env(dance);
    return (
      sin(dance * 2 * pi * 2) * 0.14 * e,
      -sin(dance * pi * 4).abs() * 2.6 * e,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Motion &&
      other.blink == blink &&
      other.wave == wave &&
      other.dance == dance;

  @override
  int get hashCode => Object.hash(blink, wave, dance);
}

/// Ingrediente que, como personaje ([face]), tiene cara, mirada y
/// animaciones.
abstract class CharacterPainter extends Box64Painter {
  const CharacterPainter(
      {this.face = false, this.look = Offset.zero, this.motion = Motion.still});

  final bool face;

  /// Hacia dónde mira (ver [foodPainter]).
  final Offset look;
  final Motion motion;

  void paintFood(Canvas c);

  @override
  void paint64(Canvas c) {
    final (lean, hop) = face ? motion.sway : (0.0, 0.0);
    if (lean == 0 && hop == 0) {
      paintFood(c);
      return;
    }
    // Baile: se mece desde la base y da brinquitos.
    c.save();
    c.translate(32, 60 + hop);
    c.rotate(lean);
    c.translate(-32, -60);
    paintFood(c);
    c.restore();
  }

  @override
  bool shouldRepaint(covariant CharacterPainter oldDelegate) =>
      oldDelegate.runtimeType != runtimeType ||
      oldDelegate.face != face ||
      oldDelegate.look != look ||
      oldDelegate.motion != motion;
}

/// Posición de la pupila: mezcla la mirada de reposo [rest] con la
/// dirección [look] según su largo (0 a 1).
Offset _gaze(Offset rest, Offset look) {
  final m = look.distance.clamp(0.0, 1.0);
  if (m == 0) return rest;
  return rest * (1 - m) + look / look.distance * (0.42 * m);
}

/// Gira [v] un ángulo [a] (para personajes dibujados inclinados).
Offset _rotate(Offset v, double a) =>
    Offset(v.dx * cos(a) - v.dy * sin(a), v.dx * sin(a) + v.dy * cos(a));

// --- Caritas ---------------------------------------------------------------

const _faceInk = Color(0xFF1A0E08);

/// Ojo redondo con pupila mirando un poco a un lado y su brillito.
/// [blink] lo va cerrando (1 = cerrado, una rayita curva).
void _eye(Canvas c, Offset p, double r,
    {Offset look = const Offset(0.2, 0.15), double blink = 0}) {
  if (blink >= 0.85) {
    c.drawPath(
      Path()
        ..moveTo(p.dx - r, p.dy)
        ..quadraticBezierTo(p.dx, p.dy + r * 0.6, p.dx + r, p.dy),
      _stroke(_faceInk, r * 0.32),
    );
    return;
  }
  c.save();
  if (blink > 0) {
    c.translate(p.dx, p.dy);
    c.scale(1, 1 - blink);
    c.translate(-p.dx, -p.dy);
  }
  c.drawCircle(p, r, Paint()..color = Colors.white);
  c.drawCircle(p, r, _stroke(_faceInk, r * 0.24));
  final pupil = p + look * r;
  c.drawCircle(pupil, r * 0.56, Paint()..color = _faceInk);
  c.drawCircle(pupil + Offset(-r * 0.2, -r * 0.24), r * 0.2,
      Paint()..color = Colors.white);
  c.restore();
}

/// Sonrisa de ancho [w] con el centro de las comisuras en [p].
void _smile(Canvas c, Offset p, double w, Color color, double stroke) {
  c.drawPath(
    Path()
      ..moveTo(p.dx - w / 2, p.dy)
      ..quadraticBezierTo(p.dx, p.dy + w * 0.6, p.dx + w / 2, p.dy),
    _stroke(color, stroke),
  );
}

/// Chapitas.
void _blush(Canvas c, Offset p, double r) =>
    c.drawCircle(p, r, Paint()..color = const Color(0x73FF6F91));

/// Guante blanco de caricatura en [p] (radio de la palma [r]), girado
/// [angle]: puño hacia el brazo (+y local), pulgar y dos líneas de dedos.
void _glove(Canvas c, Offset p, double r, double angle) {
  final white = Paint()..color = Colors.white;
  final line = _stroke(_faceInk, r * 0.2);
  c.save();
  c.translate(p.dx, p.dy);
  c.rotate(angle);
  final cuff = RRect.fromRectAndRadius(
    Rect.fromCenter(
        center: Offset(0, r * 1.05), width: r * 1.5, height: r * 0.7),
    Radius.circular(r * 0.3),
  );
  c.drawRRect(cuff, white);
  c.drawRRect(cuff, line);
  final thumb = Offset(r * 0.85, r * 0.15);
  c.drawCircle(thumb, r * 0.42, white);
  c.drawCircle(thumb, r * 0.42, line);
  c.drawCircle(Offset.zero, r, white);
  c.drawCircle(Offset.zero, r, line);
  for (final dx in [-0.32, 0.1]) {
    c.drawLine(Offset(dx * r, -r * 0.95), Offset(dx * r, -r * 0.3),
        _stroke(_faceInk, r * 0.16));
  }
  c.restore();
}

/// Brazo (línea) del cuerpo al guante y el guante. Con [motion], el brazo
/// se levanta (saludo o baile) girando desde el hombro [from]; [tilt] es la
/// inclinación del dibujo que se compensa, para que la mano suba hacia
/// arriba en pantalla.
void _arm(
    Canvas c, Offset from, Offset glove, double r, double angle, Motion motion,
    {double tilt = 0}) {
  final v = glove - from;
  final side = v.dx >= 0 ? 1.0 : -1.0;
  final (raise, swing) = motion.arm(side);
  if (raise > 0) {
    // Brazo levantado: abierto [a] radianes desde la vertical, hacia afuera.
    final a = 0.35 + swing;
    final up = atan2(-cos(a), side * sin(a)) - tilt;
    final base = atan2(v.dy, v.dx);
    var d = up - base;
    if (d > pi) d -= 2 * pi;
    if (d < -pi) d += 2 * pi;
    final ang = base + d * raise;
    glove =
        from + Offset(cos(ang), sin(ang)) * (v.distance * (1 + 0.3 * raise));
    angle += (side * a + swing * 0.6 - tilt - angle) * raise;
  }
  c.drawLine(from, glove + Offset(-sin(angle), cos(angle)) * (r * 1.3),
      _stroke(_faceInk, 1.6));
  _glove(c, glove, r, angle);
}

/// Chile rojo (la "bomba" del juego).
class ChilePainter extends CharacterPainter {
  const ChilePainter(
      {this.outline = defaultOutline, super.face, super.look, super.motion});

  static const defaultOutline = Color(0xFF5A0E0E);

  /// Como personaje ([face]): cara pícara (cejas de enojado y sonrisa con
  /// dientes), poncho de colores y guantes.
  final Color outline;

  static const _poncho = [
    Color(0xFFE4407B),
    Color(0xFFF2C230),
    Color(0xFF1FA7A0),
    Color(0xFF3FA34D),
    Color(0xFFF28C28),
    Color(0xFF8E5CC9),
  ];

  @override
  void paintFood(Canvas c) {
    final body = Path()
      ..moveTo(38, 14)
      ..cubicTo(52, 12, 56, 28, 48, 40)
      ..cubicTo(40, 52, 24, 58, 8, 58)
      ..cubicTo(20, 52, 28, 44, 32, 34)
      ..cubicTo(35, 26, 32, 18, 38, 14)
      ..close();
    c.drawPath(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFFE63B2E), Color(0xFFB3151B)],
        ).createShader(const Rect.fromLTWH(8, 12, 48, 46)),
    );
    c.drawPath(body, _stroke(outline, 2.5));

    // Brillo
    final shine = Path()
      ..moveTo(45, 21)
      ..cubicTo(48, 27, 46, 34, 41, 39);
    c.drawPath(shine, _stroke(const Color(0x8CFFFFFF), 3));

    // Cáliz y tallo
    final cap = Path()
      ..moveTo(32, 16)
      ..cubicTo(35, 9, 46, 8, 50, 14)
      ..cubicTo(46, 18, 38, 19, 32, 16)
      ..close();
    c.drawPath(cap, Paint()..color = const Color(0xFF3E8E2F));
    c.drawPath(cap, _stroke(outline, 2));
    final stem = Path()
      ..moveTo(42, 11)
      ..cubicTo(42, 6, 46, 3, 53, 3);
    c.drawPath(stem, _stroke(const Color(0xFF2F6E22), 3.5));

    if (!face) return;

    // Poncho de rayas de colores con flecos, sobre el cuerpo.
    final poncho = Path()
      ..moveTo(34, 35)
      ..lineTo(51, 37)
      ..lineTo(55, 49)
      ..lineTo(26, 52)
      ..close();
    c.save();
    c.clipPath(poncho);
    for (var k = 0; k < 8; k++) {
      c.drawRect(Rect.fromLTWH(20, 34 + k * 2.4, 40, 2.4),
          Paint()..color = _poncho[k % _poncho.length]);
    }
    c.restore();
    c.drawPath(poncho, _stroke(_faceInk, 1.1));
    final fringe = _stroke(const Color(0xFFFFF4E0), 1);
    for (var k = 0; k <= 10; k++) {
      final f = k / 10;
      final p = Offset.lerp(const Offset(26, 52), const Offset(55, 49), f)!;
      c.drawLine(p, p + const Offset(0, 2.6), fringe);
    }

    // Cara
    final gaze = _gaze(const Offset(-0.25, 0.2), look);
    _eye(c, const Offset(38.5, 24), 3.4, look: gaze, blink: motion.blink);
    _eye(c, const Offset(46.5, 26.5), 3.4, look: gaze, blink: motion.blink);
    final brow = _stroke(_faceInk, 1.8);
    c.drawLine(const Offset(34.5, 18.5), const Offset(41, 21), brow);
    c.drawLine(const Offset(44.5, 22.5), const Offset(50.5, 22), brow);
    final grin = Path()
      ..moveTo(37, 29.5)
      ..quadraticBezierTo(42, 36.5, 47.5, 31.5)
      ..close();
    c.drawPath(grin, Paint()..color = Colors.white);
    c.drawPath(grin, _stroke(_faceInk, 1.3));
    c.drawLine(const Offset(42.2, 30.6), const Offset(42, 33.4),
        _stroke(_faceInk, 0.9));

    // Guantes
    _arm(c, const Offset(31, 42), const Offset(22, 39), 3.4, -0.7, motion);
    _arm(c, const Offset(52, 42), const Offset(58, 37), 3.4, 0.6, motion);
  }

  @override
  bool shouldRepaint(covariant ChilePainter oldDelegate) =>
      oldDelegate.outline != outline || super.shouldRepaint(oldDelegate);
}

/// Frijol (valor 1), parado. Como personaje lleva sombrero, cara y guantes.
class BeanPainter extends CharacterPainter {
  const BeanPainter({super.face, super.look, super.motion});

  /// Riñón original (acostado) centrado en (33, 31); se dibuja girado 90°
  /// para que quede parado, con la muesca hacia la izquierda.
  static final _kidney = Path()
    ..moveTo(6, 32)
    ..cubicTo(6, 18, 28, 12, 44, 15)
    ..cubicTo(60, 18, 62, 40, 48, 46)
    ..cubicTo(40, 50, 36, 37, 30, 39)
    ..cubicTo(24, 41, 20, 49, 13, 46)
    ..cubicTo(8, 44, 6, 39, 6, 32)
    ..close();

  void _body(Canvas c, Offset center, double k, {required bool hilum}) {
    c.save();
    c.translate(center.dx, center.dy);
    c.rotate(pi / 2);
    c.scale(k);
    c.translate(-33, -31);
    c.drawPath(
      _kidney,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF9A4F2E), Color(0xFF55261A)],
        ).createShader(const Rect.fromLTWH(6, 12, 56, 38)),
    );
    c.drawPath(_kidney, _stroke(const Color(0xFF331509), 2 / k));
    c.drawOval(
        Rect.fromCenter(center: const Offset(30, 21), width: 22, height: 6),
        Paint()..color = const Color(0x55FFFFFF));
    if (hilum) {
      c.drawLine(const Offset(27, 41), const Offset(33, 39.5),
          _stroke(const Color(0xE6FFF4E0), 3));
    }
    c.restore();
  }

  @override
  void paintFood(Canvas c) {
    if (!face) {
      _body(c, const Offset(32, 32), 0.85, hilum: true);
      return;
    }
    _body(c, const Offset(32, 42), 0.72, hilum: false);

    // Guantes
    _arm(c, const Offset(20, 47), const Offset(11, 44), 3.4, -0.5, motion);
    _arm(c, const Offset(44, 44), const Offset(53, 37), 3.4, 0.5, motion);

    // Cara
    final gaze = _gaze(const Offset(0.2, 0.15), look);
    _eye(c, const Offset(27.5, 35), 3.6, look: gaze, blink: motion.blink);
    _eye(c, const Offset(36.5, 35), 3.6, look: gaze, blink: motion.blink);
    _blush(c, const Offset(23.5, 41), 2.2);
    _blush(c, const Offset(40.5, 41), 2.2);
    _smile(c, const Offset(32, 42), 7, const Color(0xFFFFE3C9), 1.9);

    // Sombrero de paja con listón rojo.
    const straw = Color(0xFFE6B54A);
    final edge = _stroke(const Color(0xFF8A5A12), 1.2);
    final brim =
        Rect.fromCenter(center: const Offset(32, 22.5), width: 52, height: 9);
    c.drawOval(brim, Paint()..color = straw);
    c.drawOval(brim, edge);
    final crown = Path()
      ..moveTo(23, 22)
      ..cubicTo(22, 6, 42, 6, 41, 22)
      ..close();
    c.drawPath(crown, Paint()..color = const Color(0xFFF0C764));
    c.drawPath(crown, edge);
    c.drawRect(const Rect.fromLTWH(23.2, 17.5, 17.6, 3.4),
        Paint()..color = const Color(0xFFC62F3A));
    for (var k = 0; k < 7; k++) {
      final x = 13.0 + k * 6.3;
      if (x > 21 && x < 43) continue; // bajo la copa
      c.drawCircle(
          Offset(x, 23),
          1.1,
          Paint()
            ..color =
                k.isEven ? const Color(0xFFC62F3A) : const Color(0xFF3FA34D));
    }
  }
}

/// Elote (valor 2). Como personaje lleva chaquetilla de mariachi.
class CornPainter extends CharacterPainter {
  const CornPainter({super.face, super.look, super.motion});

  @override
  void paintFood(Canvas c) {
    c.save();
    c.translate(32, 32);
    c.rotate(pi / 5);

    // Mazorca
    final cob = RRect.fromRectAndRadius(
        Rect.fromCenter(center: const Offset(0, -4), width: 20, height: 46),
        const Radius.circular(10));
    c.drawRRect(cob, Paint()..color = const Color(0xFFF4C430));
    c.drawRRect(cob, _stroke(const Color(0xFF9A6A08), 2));

    // Granos
    final kernel = Paint()..color = const Color(0xFFDDA01B);
    for (var row = 0; row < 7; row++) {
      final y = -22.0 + row * 6;
      final shift = row.isEven ? 0.0 : 2.5;
      for (final x in const [-5.0, 0.0, 5.0]) {
        final px = x + shift;
        if (px.abs() > 6) continue;
        c.drawCircle(Offset(px, y), 2.1, kernel);
      }
    }

    // Hojas
    const leaf = Color(0xFF5FA83A);
    final edge = _stroke(const Color(0xFF2F6E22), 1.6);
    final left = Path()
      ..moveTo(0, 28)
      ..quadraticBezierTo(-18, 22, -13, 0)
      ..quadraticBezierTo(-6, 14, 0, 18)
      ..close();
    final right = Path()
      ..moveTo(0, 28)
      ..quadraticBezierTo(18, 22, 13, 0)
      ..quadraticBezierTo(6, 14, 0, 18)
      ..close();
    for (final p in [left, right]) {
      c.drawPath(p, Paint()..color = leaf);
      c.drawPath(p, edge);
    }

    if (face) {
      // Chaquetilla negra de mariachi: camisa blanca, moño rojo,
      // botonadura y bordado dorados.
      const gold = Color(0xFFE8C04A);
      final jacket = Path()
        ..moveTo(-12, -1)
        ..lineTo(12, -1)
        ..lineTo(13, 15)
        ..quadraticBezierTo(0, 19, -13, 15)
        ..close();
      c.drawPath(jacket, Paint()..color = const Color(0xFF1E1E26));
      c.drawPath(jacket, _stroke(gold, 0.9));
      c.drawPath(
        Path()
          ..moveTo(-4, -1)
          ..lineTo(4, -1)
          ..lineTo(0, 9)
          ..close(),
        Paint()..color = Colors.white,
      );
      final dot = Paint()..color = gold;
      for (final y in [3.0, 7.0, 11.0]) {
        c.drawCircle(Offset(-6.5, y), 1.1, dot);
        c.drawCircle(Offset(6.5, y), 1.1, dot);
      }
      final curl = _stroke(gold, 0.9);
      for (final dx in [-9.0, 9.0]) {
        c.drawArc(Rect.fromCenter(center: Offset(dx, 3), width: 4, height: 4),
            0, pi * 1.5, false, curl);
      }
      const red = Color(0xFFC62F3A);
      c.drawPath(
          Path()
            ..moveTo(0, -0.5)
            ..lineTo(-5, -3)
            ..lineTo(-5, 2)
            ..close(),
          Paint()..color = red);
      c.drawPath(
          Path()
            ..moveTo(0, -0.5)
            ..lineTo(5, -3)
            ..lineTo(5, 2)
            ..close(),
          Paint()..color = red);
      c.drawCircle(const Offset(0, -0.5), 1.3, Paint()..color = red);

      // Cara (se inclina con la mazorca).
      // La mazorca está girada: la mirada se gira al revés para que apunte
      // bien en pantalla.
      final gaze = _gaze(const Offset(0.2, 0.15), _rotate(look, -pi / 5));
      _eye(c, const Offset(-4.6, -13), 3.7, look: gaze, blink: motion.blink);
      _eye(c, const Offset(4.6, -13), 3.7, look: gaze, blink: motion.blink);
      _blush(c, const Offset(-7.2, -7.5), 2);
      _blush(c, const Offset(7.2, -7.5), 2);
      _smile(c, const Offset(0, -7.5), 6.5, const Color(0xFF7A4A08), 1.8);

      // Guantes a los lados de la chaquetilla.
      _arm(c, const Offset(-12, 3), const Offset(-17, -4), 3.4, -0.4, motion,
          tilt: pi / 10);
      _arm(c, const Offset(12, 3), const Offset(17, -4), 3.4, 0.4, motion,
          tilt: pi / 10);
    }
    c.restore();
  }
}

/// Medio aguacate (valor 3). Como personaje lleva bigote estilo Zapata y
/// guantes.
class AvocadoPainter extends CharacterPainter {
  const AvocadoPainter({super.face, super.look, super.motion});

  @override
  void paintFood(Canvas c) {
    // Como personaje se encoge un poco para dejar lugar a los guantes.
    if (face) {
      c.save();
      c.translate(32, 34);
      c.scale(0.8);
      c.translate(-32, -34);
    }
    final outer = Path()
      ..moveTo(32, 5)
      ..cubicTo(42, 5, 44, 18, 48, 28)
      ..cubicTo(57, 44, 49, 60, 32, 60)
      ..cubicTo(15, 60, 7, 44, 16, 28)
      ..cubicTo(20, 18, 22, 5, 32, 5)
      ..close();
    c.drawPath(outer, Paint()..color = const Color(0xFF2F5D1E));
    c.drawPath(outer, _stroke(const Color(0xFF1C3A12), 2));

    // Pulpa
    c.save();
    c.translate(32, 36);
    c.scale(0.8);
    c.translate(-32, -36);
    c.drawPath(
      outer,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, 0.25),
          radius: 0.7,
          colors: [Color(0xFFE6EFA0), Color(0xFFB9D26A)],
        ).createShader(const Rect.fromLTWH(7, 5, 50, 55)),
    );
    c.restore();

    // Hueso
    c.drawCircle(
        const Offset(32, 40), 9.5, Paint()..color = const Color(0xFF8B5A2B));
    c.drawCircle(
        const Offset(32, 40), 9.5, _stroke(const Color(0xFF5A3418), 1.5));
    c.drawCircle(
        const Offset(29, 37), 3, Paint()..color = const Color(0x66FFFFFF));

    if (!face) return;

    // Cara en la pulpa, arriba del hueso, con bigotazo caído.
    final gaze = _gaze(const Offset(0.2, 0.15), look);
    _eye(c, const Offset(26.5, 21.5), 3.9, look: gaze, blink: motion.blink);
    _eye(c, const Offset(37.5, 21.5), 3.9, look: gaze, blink: motion.blink);
    _blush(c, const Offset(21.5, 27), 2.2);
    _blush(c, const Offset(42.5, 27), 2.2);
    const stache = Color(0xFF2A1A0E);
    for (final m in [1.0, -1.0]) {
      double x(double v) => 32 + m * (v - 32);
      final half = Path()
        ..moveTo(32, 26.5)
        ..cubicTo(x(28), 24.5, x(22), 25, x(20.5), 29)
        ..cubicTo(x(19.5), 32, x(20.5), 35, x(18), 38)
        ..cubicTo(x(23), 36, x(25), 31.5, 32, 30.5)
        ..close();
      c.drawPath(half, Paint()..color = stache);
    }
    c.drawLine(const Offset(27, 27.5), const Offset(23, 29),
        _stroke(const Color(0x55FFFFFF), 0.9));
    c.restore();

    // Guantes (fuera de la escala del cuerpo).
    _arm(c, const Offset(14, 40), const Offset(8, 34), 3.4, -0.5, motion);
    _arm(c, const Offset(50, 40), const Offset(56, 34), 3.4, 0.5, motion);
  }
}

// Colores del barro pintado (como las cazuelas de Tlaquepaque).
const _paintCream = Color(0xFFF6E3C4);
const _paintGreen = Color(0xFF4E9A78);
const _paintGreenDark = Color(0xFF2F6B50);

Offset _polar(double radius, double angle) =>
    Offset(cos(angle), sin(angle)) * radius;

/// Sombra bajo la olla y su borde de barro con puntitos pintados.
void _paintPotRim(Canvas c, Offset ctr, double r) {
  c.drawCircle(
    ctr + Offset(r * 0.04, r * 0.08),
    r * 0.95,
    Paint()
      ..color = const Color(0x4D000000)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.06),
  );
  c.drawCircle(
    ctr,
    r * 0.96,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFCF7243), Color(0xFF6E2C14)],
      ).createShader(Rect.fromCircle(center: ctr, radius: r * 0.96)),
  );
  final dot = Paint()..color = _paintCream.withValues(alpha: 0.85);
  for (var k = 0; k < 30; k++) {
    c.drawCircle(ctr + _polar(r * 0.915, k * 2 * pi / 30), r * 0.016, dot);
  }
}

/// Radio de la tapa respecto a la mitad de la casilla.
const lidRadiusFactor = 0.83;

/// Puntos de apoyo del asa sobre la tapa.
(Offset, Offset) _handleFeet(Offset ctr, double r) =>
    (ctr + Offset(-r * 0.34, r * 0.03), ctr + Offset(r * 0.34, -r * 0.03));

Path _arch(Offset start, Offset mid, Offset end) => Path()
  ..moveTo(start.dx, start.dy)
  ..quadraticBezierTo(mid.dx, mid.dy, end.dx, end.dy);

/// Arco verde del asa con su brillo. [dim] lo oscurece (capa inferior del
/// asa en 3D).
void _paintHandleArch(Canvas c, Offset ctr, double r, {bool dim = false}) {
  final (a1, a2) = _handleFeet(ctr, r);
  final handle = _arch(a1, ctr + Offset(0, -r * 0.12), a2);
  c.drawPath(handle, _stroke(_paintGreenDark, r * 0.17));
  c.drawPath(
      handle, _stroke(dim ? const Color(0xFF3A7D5E) : _paintGreen, r * 0.12));
  if (dim) return;
  c.drawPath(
    _arch(a1 + Offset(r * 0.04, -r * 0.03), ctr + Offset(0, -r * 0.16),
        a2 + Offset(-r * 0.04, -r * 0.05)),
    _stroke(const Color(0x8CFFFFFF), r * 0.035),
  );
}

/// Tapa de olla de barro vista desde arriba (reverso de las casillas):
/// domo esmaltado, asa de arco verde y decoración de puntos.
class LidPainter extends CustomPainter {
  const LidPainter({this.pot = true, this.handle = true, this.shade = 0});

  /// Dibuja también el borde de la olla alrededor (en el tablero, sí; la
  /// tapa que sale volando, no).
  final bool pot;

  /// Dibuja el arco del asa. Sin él quedan su sombra y sus pies, para que
  /// la tapa en 3D dibuje el arco en una capa aparte, en relieve.
  final bool handle;

  /// Oscurecimiento por inclinación (0 de frente, 1 de canto).
  final double shade;

  @override
  void paint(Canvas c, Size s) {
    final ctr = s.center(Offset.zero);
    final r = s.shortestSide / 2;

    if (pot) {
      _paintPotRim(c, ctr, r);
      // Ranura entre la olla y la tapa.
      c.drawCircle(ctr, r * 0.865, Paint()..color = const Color(0xFF4A1C0C));
    }

    // Domo de la tapa: claro arriba a la izquierda, oscuro hacia el borde.
    final lidR = r * lidRadiusFactor;
    c.drawCircle(
      ctr,
      lidR,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.35),
          radius: 1.05,
          colors: [
            Color(0xFFEC9A66),
            Color(0xFFCB6B3C),
            Color(0xFFA94F26),
            Color(0xFF7A3216),
          ],
          stops: [0, 0.35, 0.75, 1],
        ).createShader(Rect.fromCircle(center: ctr, radius: lidR)),
    );

    // Banda de puntitos cerca del borde de la tapa.
    final dot = Paint()..color = _paintCream;
    final green = Paint()..color = _paintGreen;
    for (var k = 0; k < 28; k++) {
      c.drawCircle(ctr + _polar(r * 0.74, k * 2 * pi / 28), r * 0.022, dot);
    }

    // Rosetas: punto verde rodeado de puntos crema.
    for (var k = 0; k < 6; k++) {
      final a = k * pi / 3 + pi / 6;
      final p = ctr + _polar(r * 0.5, a);
      c.drawCircle(p, r * 0.055, green);
      for (var j = 0; j < 7; j++) {
        c.drawCircle(p + _polar(r * 0.1, a + j * 2 * pi / 7), r * 0.024, dot);
      }
    }
    // Entre rosetas, dos puntos en línea hacia el borde.
    for (var k = 0; k < 6; k++) {
      final a = k * pi / 3;
      c.drawCircle(ctr + _polar(r * 0.52, a), r * 0.02, dot);
      c.drawCircle(ctr + _polar(r * 0.62, a), r * 0.02, dot);
    }

    // Brillo del esmalte.
    c.save();
    c.translate(ctr.dx - r * 0.3, ctr.dy - r * 0.42);
    c.rotate(-0.5);
    final hl =
        Rect.fromCenter(center: Offset.zero, width: r * 0.62, height: r * 0.26);
    c.drawOval(
      hl,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x73FFFFFF), Color(0x00FFFFFF)],
        ).createShader(hl),
    );
    c.restore();

    // Asa de arco: sombra (más lejos al centro, donde el arco está más alto),
    // pies pegados a la tapa y el arco verde con su brillo.
    final (a1, a2) = _handleFeet(ctr, r);
    c.drawPath(
      _arch(a1 + Offset(r * 0.02, r * 0.04), ctr + Offset(r * 0.1, r * 0.16),
          a2 + Offset(r * 0.02, r * 0.04)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = r * 0.15
        ..color = const Color(0x59000000)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.04),
    );
    final foot = Paint()..color = const Color(0xFF8E3B1C);
    for (final f in [a1, a2]) {
      c.drawOval(
          Rect.fromCenter(center: f, width: r * 0.2, height: r * 0.15), foot);
    }
    if (handle) _paintHandleArch(c, ctr, r);

    if (shade > 0) {
      c.drawCircle(ctr, lidR,
          Paint()..color = Colors.black.withValues(alpha: 0.5 * shade));
    }
  }

  @override
  bool shouldRepaint(covariant LidPainter old) =>
      old.pot != pot || old.handle != handle || old.shade != shade;
}

/// Arco del asa solo (capa en relieve de la tapa en 3D).
class HandlePainter extends CustomPainter {
  const HandlePainter({this.dim = false});

  final bool dim;

  @override
  void paint(Canvas c, Size s) =>
      _paintHandleArch(c, s.center(Offset.zero), s.shortestSide / 2, dim: dim);

  @override
  bool shouldRepaint(covariant HandlePainter old) => old.dim != dim;
}

/// Una capa del canto de la tapa (barro sin esmalte), para darle grosor.
class LidEdgePainter extends CustomPainter {
  const LidEdgePainter(this.color);

  final Color color;

  @override
  void paint(Canvas c, Size s) => c.drawCircle(s.center(Offset.zero),
      s.shortestSide / 2 * lidRadiusFactor, Paint()..color = color);

  @override
  bool shouldRepaint(covariant LidEdgePainter old) => old.color != color;
}

/// Cara de abajo de la tapa: barro mate sin pintar, con las marcas del
/// torno. [shade] la oscurece por inclinación.
class LidUndersidePainter extends CustomPainter {
  const LidUndersidePainter({this.shade = 0});

  final double shade;

  @override
  void paint(Canvas c, Size s) {
    final ctr = s.center(Offset.zero);
    final r = s.shortestSide / 2 * lidRadiusFactor;
    c.drawCircle(
      ctr,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0.2, 0.2),
          colors: [Color(0xFFC9784A), Color(0xFF9A4A26)],
        ).createShader(Rect.fromCircle(center: ctr, radius: r)),
    );
    final ring = _stroke(const Color(0x33FFF4E0), r * 0.03);
    for (final f in [0.3, 0.55, 0.8]) {
      c.drawCircle(ctr, r * f, ring);
    }
    c.drawCircle(ctr, r, _stroke(const Color(0xFF6E2C14), r * 0.06));
    if (shade > 0) {
      c.drawCircle(
          ctr, r, Paint()..color = Colors.black.withValues(alpha: 0.5 * shade));
    }
  }

  @override
  bool shouldRepaint(covariant LidUndersidePainter old) => old.shade != shade;
}

/// Olla destapada vista desde arriba: borde de barro e interior de [fill],
/// más oscuro hacia las paredes para dar profundidad.
class PotInsidePainter extends CustomPainter {
  const PotInsidePainter({required this.fill, this.ring});

  final Color fill;

  /// Anillo de realce (por ejemplo, chiles revelados al perder).
  final Color? ring;

  @override
  void paint(Canvas c, Size s) {
    final ctr = s.center(Offset.zero);
    final r = s.shortestSide / 2;
    _paintPotRim(c, ctr, r);
    final inner = r * 0.84;
    c.drawCircle(
      ctr,
      inner,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0.12, 0.18),
          radius: 1.0,
          colors: [fill, Color.lerp(fill, Colors.black, 0.35)!],
          stops: const [0.55, 1],
        ).createShader(Rect.fromCircle(center: ctr, radius: inner)),
    );
    c.drawCircle(ctr, inner, _stroke(const Color(0x40000000), r * 0.04));
    if (ring != null) {
      c.drawCircle(ctr, r * 0.86, _stroke(ring!, r * 0.08));
    }
  }

  @override
  bool shouldRepaint(covariant PotInsidePainter old) =>
      old.fill != fill || old.ring != ring;
}

/// Cazuela de barro con tapa vista de lado (como las de Tlaquepaque), para
/// mostrar la suma de una pista: cuerpo ancho y bajo con brillo, borde, tapa
/// en domo con asa de arco verde, asas verdes a los lados y puntos pintados.
/// La suma se escribe encima, sobre el cuerpo (centro en ~72 % del alto).
class PotSidePainter extends CustomPainter {
  const PotSidePainter();

  static const _outline = Color(0xFF5A2410);

  @override
  void paint(Canvas c, Size s) {
    final w = s.width;
    final h = s.height;
    final line = _stroke(_outline, max(1.0, h * 0.035));
    final cream = Paint()..color = _paintCream;
    final green = Paint()..color = _paintGreen;

    // Asas de los lados (detrás del cuerpo): lazos verdes junto al borde.
    for (final dir in [-1.0, 1.0]) {
      final x0 = w / 2 + dir * w * 0.42;
      final loop = Path()
        ..moveTo(x0, h * 0.46)
        ..cubicTo(x0 + dir * w * 0.1, h * 0.44, x0 + dir * w * 0.1, h * 0.3,
            x0 - dir * w * 0.01, h * 0.33);
      c.drawPath(loop, _stroke(_paintGreenDark, h * 0.11));
      c.drawPath(loop, _stroke(_paintGreen, h * 0.065));
    }

    // Cuerpo: ancho arriba, panzón y con base más angosta.
    final body = Path()
      ..moveTo(w * 0.08, h * 0.44)
      ..cubicTo(w * 0.0, h * 0.62, w * 0.12, h * 0.98, w * 0.3, h * 0.98)
      ..lineTo(w * 0.7, h * 0.98)
      ..cubicTo(w * 0.88, h * 0.98, w * 1.0, h * 0.62, w * 0.92, h * 0.44)
      ..close();
    final bodyRect = Rect.fromLTWH(0, h * 0.44, w, h * 0.54);
    c.drawPath(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFD9774A), Color(0xFFB5532B), Color(0xFF7E3419)],
          stops: [0, 0.45, 1],
        ).createShader(bodyRect),
    );
    // Brillo del esmalte a la izquierda.
    c.save();
    c.clipPath(body);
    final shine = Rect.fromLTWH(w * 0.12, h * 0.5, w * 0.22, h * 0.3);
    c.drawOval(
      shine,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x59FFFFFF), Color(0x00FFFFFF)],
        ).createShader(shine),
    );
    // Puntos pintados: fila crema bajo el borde y puntitos verdes abajo.
    for (var k = 0; k < 9; k++) {
      c.drawCircle(Offset(w * (0.14 + k * 0.09), h * 0.53), h * 0.028, cream);
    }
    for (var k = 0; k < 5; k++) {
      c.drawCircle(Offset(w * (0.26 + k * 0.12), h * 0.91), h * 0.026, green);
    }
    c.restore();
    c.drawPath(body, line);

    // Borde de la boca.
    final rim = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.05, h * 0.38, w * 0.9, h * 0.1),
      Radius.circular(h * 0.05),
    );
    c.drawRRect(rim, Paint()..color = const Color(0xFFCB6B3C));
    c.drawRRect(rim, line);

    // Tapa en domo.
    final lid = Path()
      ..moveTo(w * 0.13, h * 0.39)
      ..cubicTo(w * 0.18, h * 0.1, w * 0.82, h * 0.1, w * 0.87, h * 0.39)
      ..close();
    c.drawPath(
      lid,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEC9A66), Color(0xFFB5532B)],
        ).createShader(Rect.fromLTWH(w * 0.13, h * 0.12, w * 0.74, h * 0.27)),
    );
    // Puntos de la tapa: crema alternando con verde, siguiendo el domo.
    for (var k = 0; k < 7; k++) {
      final x = w * (0.24 + k * 0.087);
      final dx = (x / w - 0.5) / 0.37; // -1 a 1
      final y = h * (0.33 - 0.07 * (1 - dx * dx));
      c.drawCircle(Offset(x, y), h * 0.03, k.isEven ? cream : green);
    }
    c.drawPath(lid, line);

    // Asa de arco verde arriba de la tapa.
    final arch = Path()
      ..moveTo(w * 0.38, h * 0.2)
      ..quadraticBezierTo(w * 0.5, h * -0.02, w * 0.62, h * 0.2);
    c.drawPath(arch, _stroke(_paintGreenDark, h * 0.12));
    c.drawPath(arch, _stroke(_paintGreen, h * 0.07));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Mantel de rayas con flecos arriba y abajo (fondo del tablero).
class TableclothPainter extends CustomPainter {
  const TableclothPainter({this.fringe = 8});

  /// Alto de los flecos.
  final double fringe;

  @override
  void paint(Canvas c, Size s) {
    final cloth = RRect.fromRectAndRadius(
      Rect.fromLTRB(0, fringe, s.width, s.height - fringe),
      const Radius.circular(8),
    );

    // Flecos
    final f = _stroke(Pal.clothFringe, 2);
    for (var x = 6.0; x < s.width - 4; x += 5) {
      c.drawLine(Offset(x, fringe + 2), Offset(x, 1), f);
      c.drawLine(Offset(x, s.height - fringe - 2), Offset(x, s.height - 1), f);
    }

    c.drawRRect(
      cloth.shift(const Offset(0, 3)),
      Paint()
        ..color = const Color(0x33000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    c.save();
    c.clipRRect(cloth);
    c.drawRect(cloth.outerRect, Paint()..color = Pal.clothBase);

    // Rayas tipo sarape: bandas anchas y finas que se repiten.
    final stripes = Pal.clothStripes;
    final line = Paint()..color = const Color(0x1F3B2314);
    var y = cloth.top + 10;
    var k = 0;
    while (y < cloth.bottom) {
      final col = stripes[k % stripes.length];
      c.drawRect(Rect.fromLTWH(0, y, s.width, 14), Paint()..color = col);
      c.drawRect(Rect.fromLTWH(0, y + 18, s.width, 3),
          Paint()..color = stripes[(k + 2) % stripes.length]);
      c.drawRect(Rect.fromLTWH(0, y - 2, s.width, 1), line);
      c.drawRect(Rect.fromLTWH(0, y + 15, s.width, 1), line);
      y += 46;
      k++;
    }
    c.restore();
  }

  @override
  bool shouldRepaint(covariant TableclothPainter old) => old.fringe != fringe;
}
