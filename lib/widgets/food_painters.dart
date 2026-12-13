import 'dart:math';

import 'package:flutter/material.dart';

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

// --- Luz, volumen y caritas -------------------------------------------------
//
// Todos los personajes tienen la luz arriba a la derecha: un brillo suave de
// ese lado, sombra propia abajo a la izquierda, un filo de luz rebotada en el
// borde de la sombra y brillos especulares según el material. Los contornos
// son de un tono oscuro del mismo color, no negros.

const _faceInk = Color(0xFF24140C);

/// Da volumen a [body]: luz en [lightAt], sombra en [shadowAt] (en
/// coordenadas de su caja, -1 a 1) y, con [rim], un filo de luz rebotada en
/// el borde contrario a la luz.
void _volume(
  Canvas c,
  Path body, {
  required Color light,
  required Color shadow,
  Color? rim,
  double rimWidth = 1.6,
  Alignment lightAt = const Alignment(0.55, -0.6),
  Alignment shadowAt = const Alignment(-0.75, 0.85),
}) {
  final b = body.getBounds();
  c.save();
  c.clipPath(body);
  c.drawRect(
    b,
    Paint()
      ..shader = RadialGradient(
        center: lightAt,
        radius: 0.85,
        colors: [light, light.withValues(alpha: 0)],
      ).createShader(b),
  );
  c.drawRect(
    b,
    Paint()
      ..shader = RadialGradient(
        center: shadowAt,
        radius: 0.95,
        colors: [shadow, shadow.withValues(alpha: 0)],
      ).createShader(b),
  );
  if (rim != null) {
    // Lo que queda del cuerpo al restarle el mismo cuerpo movido hacia la
    // luz: una lunita en el borde de la sombra.
    final dir = Offset(lightAt.x, lightAt.y);
    final shift = dir / dir.distance * rimWidth;
    final crescent =
        Path.combine(PathOperation.difference, body, body.shift(shift));
    c.drawPath(crescent, Paint()..color = rim);
  }
  c.restore();
}

/// Sombra suave en el piso bajo el personaje.
void _groundShadow(Canvas c, Offset p, double w, double h) {
  final r = Rect.fromCenter(center: p, width: w, height: h);
  c.drawOval(
    r,
    Paint()
      ..shader = const RadialGradient(
        colors: [Color(0x38000000), Color(0x00000000)],
        stops: [0.2, 1],
      ).createShader(r),
  );
}

/// Brillo especular: un óvalo suave y un puntito más fuerte.
void _sparkle(Canvas c, Offset p, double w, double h, double angle,
    {double alpha = 0.55}) {
  c.save();
  c.translate(p.dx, p.dy);
  c.rotate(angle);
  c.drawOval(
    Rect.fromCenter(center: Offset.zero, width: w, height: h),
    Paint()..color = Colors.white.withValues(alpha: alpha),
  );
  c.drawCircle(Offset(w * 0.32, -h * 0.05), h * 0.32,
      Paint()..color = Colors.white.withValues(alpha: min(1.0, alpha + 0.35)));
  c.restore();
}

/// Ojo de caricatura: blanco con sombra arriba, iris café con pupila y dos
/// brillos. [look] mueve el iris; [blink] lo va cerrando (1 = cerrado, una
/// curva).
void _eye(Canvas c, Offset p, double r,
    {Offset look = const Offset(0.2, 0.15), double blink = 0}) {
  if (blink >= 0.85) {
    c.drawPath(
      Path()
        ..moveTo(p.dx - r * 1.05, p.dy - r * 0.1)
        ..quadraticBezierTo(
            p.dx, p.dy + r * 0.75, p.dx + r * 1.05, p.dy - r * 0.1),
      _stroke(_faceInk, r * 0.34),
    );
    return;
  }
  c.save();
  if (blink > 0) {
    c.translate(p.dx, p.dy);
    c.scale(1, 1 - blink);
    c.translate(-p.dx, -p.dy);
  }
  final ball = Rect.fromCircle(center: p, radius: r);
  c.drawOval(
    ball,
    Paint()
      ..shader = const RadialGradient(
        center: Alignment(0, 0.35),
        radius: 0.9,
        colors: [Colors.white, Color(0xFFE2DCEA)],
      ).createShader(ball),
  );
  c.save();
  c.clipPath(Path()..addOval(ball));
  // Iris y pupila (recortados al ojo, aunque miren muy a un lado).
  final iris = p + look * r * 0.95;
  final irisRect = Rect.fromCircle(center: iris, radius: r * 0.64);
  c.drawOval(
    irisRect,
    Paint()
      ..shader = const RadialGradient(
        center: Alignment(0, 0.4),
        colors: [Color(0xFF8A5A2E), Color(0xFF3A210E)],
      ).createShader(irisRect),
  );
  c.drawCircle(iris, r * 0.36, Paint()..color = const Color(0xFF120804));
  // Sombra del párpado de arriba.
  final lid = Rect.fromLTWH(p.dx - r, p.dy - r, r * 2, r * 0.7);
  c.drawRect(
    lid,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x473A2440), Color(0x003A2440)],
      ).createShader(lid),
  );
  c.restore();
  c.drawCircle(iris + Offset(r * 0.2, -r * 0.24), r * 0.21,
      Paint()..color = Colors.white);
  c.drawCircle(iris + Offset(-r * 0.2, r * 0.22), r * 0.09,
      Paint()..color = const Color(0xD9FFFFFF));
  // Contorno, más grueso arriba (el párpado).
  c.drawOval(ball, _stroke(_faceInk, r * 0.18));
  c.drawArc(ball, pi * 1.08, pi * 0.84, false, _stroke(_faceInk, r * 0.32));
  c.restore();
}

/// Boca abierta sonriente de ancho [w], con lengua. [color] es su contorno.
void _smile(Canvas c, Offset p, double w, Color color, double stroke) {
  final mouth = Path()
    ..moveTo(p.dx - w / 2, p.dy)
    ..quadraticBezierTo(p.dx, p.dy + w * 0.12, p.dx + w / 2, p.dy)
    ..quadraticBezierTo(p.dx + w * 0.3, p.dy + w * 0.75, p.dx, p.dy + w * 0.72)
    ..quadraticBezierTo(p.dx - w * 0.3, p.dy + w * 0.75, p.dx - w / 2, p.dy)
    ..close();
  c.drawPath(mouth, Paint()..color = const Color(0xFF5A1414));
  c.save();
  c.clipPath(mouth);
  c.drawOval(
    Rect.fromCenter(
        center: Offset(p.dx, p.dy + w * 0.7), width: w * 0.62, height: w * 0.5),
    Paint()..color = const Color(0xFFE86A7A),
  );
  c.restore();
  c.drawPath(mouth, _stroke(color, stroke * 0.7));
  // Comisuras.
  for (final s in [-1.0, 1.0]) {
    c.drawLine(
        Offset(p.dx + s * w / 2, p.dy),
        Offset(p.dx + s * (w / 2 + w * 0.1), p.dy - w * 0.08),
        _stroke(color, stroke * 0.6));
  }
}

/// Chapitas difuminadas.
void _blush(Canvas c, Offset p, double r) {
  final rect = Rect.fromCenter(center: p, width: r * 2.6, height: r * 1.7);
  c.drawOval(
    rect,
    Paint()
      ..shader = const RadialGradient(
        colors: [Color(0x99FF6F91), Color(0x00FF6F91)],
      ).createShader(rect),
  );
}

const _gloveInk = Color(0xFF2C2440);

/// Guante blanco de caricatura en [p] (radio de la palma [r]), girado
/// [angle]: puño hacia el brazo (+y local), pulgar y dos líneas de dedos,
/// con sombra abajo.
void _glove(Canvas c, Offset p, double r, double angle) {
  Paint fill(Rect rect) => Paint()
    ..shader = const LinearGradient(
      begin: Alignment.topRight,
      end: Alignment.bottomLeft,
      colors: [Colors.white, Color(0xFFD5D9E6)],
    ).createShader(rect);
  final line = _stroke(_gloveInk, r * 0.18);
  c.save();
  c.translate(p.dx, p.dy);
  c.rotate(angle);
  final cuffRect = Rect.fromCenter(
      center: Offset(0, r * 1.05), width: r * 1.55, height: r * 0.72);
  final cuff = RRect.fromRectAndRadius(cuffRect, Radius.circular(r * 0.32));
  c.drawRRect(cuff, fill(cuffRect));
  c.drawRRect(cuff, line);
  c.drawLine(Offset(-r * 0.5, r * 1.05), Offset(r * 0.5, r * 1.05),
      _stroke(const Color(0x332C2440), r * 0.12));
  final thumbRect =
      Rect.fromCircle(center: Offset(r * 0.85, r * 0.15), radius: r * 0.44);
  c.drawOval(thumbRect, fill(thumbRect));
  c.drawOval(thumbRect, line);
  final palm = Rect.fromCircle(center: Offset.zero, radius: r);
  c.drawOval(palm, fill(palm));
  c.drawOval(palm, line);
  for (final dx in [-0.32, 0.12]) {
    c.drawLine(Offset(dx * r, -r * 0.92), Offset(dx * r, -r * 0.32),
        _stroke(const Color(0x992C2440), r * 0.14));
  }
  c.drawCircle(Offset(r * 0.3, -r * 0.35), r * 0.22,
      Paint()..color = const Color(0xE6FFFFFF));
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
      _stroke(_faceInk, 1.9));
  _glove(c, glove, r, angle);
}

// --- Accesorios -------------------------------------------------------------

/// Máscara de luchador sobre la cabeza [head] (la silueta del cuerpo):
/// roja con orilla dorada abajo, marcos dorados de flama alrededor de los
/// ojos y una franja en la frente. Deja la boca descubierta. Los ojos se
/// dibujan después, encima.
void _luchadorMask(Canvas c, Path head) {
  // Cubre de la coronilla a las mejillas; abajo, un arco deja libre la
  // boca.
  final cover = Path()
    ..moveTo(0, 0)
    ..lineTo(64, 0)
    ..lineTo(64, 43.5)
    ..quadraticBezierTo(32, 36.5, 0, 43.5)
    ..close();
  final mask = Path.combine(PathOperation.intersect, head, cover);
  final r = mask.getBounds();
  c.drawPath(
    mask,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [Color(0xFFF2454E), Color(0xFFC21F2B), Color(0xFF7E1019)],
        stops: [0, 0.5, 1],
      ).createShader(r),
  );
  c.save();
  c.clipPath(mask);
  // Franja dorada al centro de la frente, con filetes blancos.
  final stripe = Path()
    ..moveTo(29.6, r.top - 1)
    ..lineTo(34.4, r.top - 1)
    ..lineTo(33, 30)
    ..lineTo(31, 30)
    ..close();
  c.drawPath(
    stripe,
    Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFFFE27A), Color(0xFFE0A11A)],
      ).createShader(stripe.getBounds()),
  );
  for (final dx in [-1.0, 1.0]) {
    c.drawLine(Offset(32 + dx * 3.3, r.top), Offset(32 + dx * 1.6, 30.5),
        _stroke(const Color(0xCCFFFFFF), 0.6));
  }
  // Alrededor de cada ojo, un aro dorado con una flama hacia afuera.
  for (final (e, s) in [
    (const Offset(27, 34.5), -1.0),
    (const Offset(37, 34.5), 1.0),
  ]) {
    Offset at(double x, double y) => e + Offset(s * x, y);
    final flame = Path()
      ..moveTo(at(1.6, -4.2).dx, at(1.6, -4.2).dy)
      ..quadraticBezierTo(at(5.6, -5.4).dx, at(5.6, -5.4).dy, at(8.6, -9.4).dx,
          at(8.6, -9.4).dy)
      ..quadraticBezierTo(
          at(9.6, -3.4).dx, at(9.6, -3.4).dy, at(6.4, 0.8).dx, at(6.4, 0.8).dy)
      ..quadraticBezierTo(
          at(8.6, 1.2).dx, at(8.6, 1.2).dy, at(9.4, 3.2).dx, at(9.4, 3.2).dy)
      ..quadraticBezierTo(
          at(6.8, 4.6).dx, at(6.8, 4.6).dy, at(3.4, 3.4).dx, at(3.4, 3.4).dy)
      ..close();
    c.drawPath(
      flame,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFE680), Color(0xFFE8A915)],
        ).createShader(flame.getBounds()),
    );
    c.drawPath(flame, _stroke(const Color(0xFF8A5A06), 0.7));
    c.drawCircle(e, 4.5, _stroke(const Color(0xFF6A3A06), 2.1));
    c.drawCircle(e, 4.5, _stroke(const Color(0xFFF2C230), 1.3));
    c.drawCircle(e, 5.25, _stroke(const Color(0xB3FFFFFF), 0.5));
  }
  c.restore();
  _volume(c, mask,
      light: const Color(0x4DFFB8B0),
      shadow: const Color(0x80400008),
      rim: const Color(0x59FF8C8C),
      rimWidth: 1.2);
  // Orilla dorada abajo de la máscara, y el contorno de la cabeza encima.
  c.save();
  c.clipPath(head);
  final hem = Path()
    ..moveTo(0, 43.5)
    ..quadraticBezierTo(32, 36.5, 64, 43.5);
  c.drawPath(hem, _stroke(const Color(0xFF6A3A06), 2.4));
  c.drawPath(hem, _stroke(const Color(0xFFF2C230), 1.3));
  c.restore();
  c.drawPath(head, _stroke(const Color(0xFF2B1006), 1.7));
  // Brillo de tela satinada arriba a la derecha.
  _sparkle(c, Offset(r.right - r.width * 0.28, r.top + r.height * 0.16),
      r.width * 0.24, r.height * 0.1, -0.8,
      alpha: 0.35);
}

/// Bigotazo caído estilo Zapata, con su centro de arriba en [at], a escala
/// [scale] (1 = 28 de ancho) y girado [angle].
void _mustache(Canvas c, Offset at, double scale, double angle) {
  c.save();
  c.translate(at.dx, at.dy);
  c.rotate(angle);
  c.scale(scale);
  c.translate(-32, -27);
  for (final m in [1.0, -1.0]) {
    double x(double v) => 32 + m * (v - 32);
    final half = Path()
      ..moveTo(32, 26.5)
      ..cubicTo(x(28), 24.5, x(22), 25, x(20.5), 29)
      ..cubicTo(x(19.5), 32, x(20.5), 35, x(18), 38)
      ..cubicTo(x(23), 36, x(25), 31.5, 32, 30.5)
      ..close();
    c.drawPath(
      half,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF4A2E18), Color(0xFF140A04)],
        ).createShader(half.getBounds()),
    );
    c.drawPath(
        Path()
          ..moveTo(x(30), 27.2)
          ..cubicTo(x(26.5), 26.4, x(23), 27, x(22), 30),
        _stroke(const Color(0x66FFE0C0), 0.7));
  }
  c.restore();
}

/// Sombrero de paja tejida con listón rojo bordado: el ala centrada en
/// [brim], a escala [scale] (1 = ala de 52 de ancho). Con [shadowOn], el
/// ala hace sombra sobre esa silueta.
void _sombrero(Canvas c, Offset brim, double scale, {Path? shadowOn}) {
  if (shadowOn != null) {
    c.save();
    c.clipPath(shadowOn);
    c.drawOval(
        Rect.fromCenter(
            center: brim + Offset(-1 * scale, 4 * scale),
            width: 34 * scale,
            height: 7 * scale),
        Paint()..color = const Color(0x55180802));
    c.restore();
  }
  c.save();
  c.translate(brim.dx, brim.dy);
  c.scale(scale);
  c.translate(-32, -22.5);
  const edge = Color(0xFF7A4E10);
  final weave = _stroke(const Color(0x2E6A3E08), 0.6);
  void woven(Path shape) {
    final r = shape.getBounds();
    c.save();
    c.clipPath(shape);
    for (var x = r.left - r.height; x < r.right; x += 2.4) {
      c.drawLine(Offset(x, r.bottom), Offset(x + r.height, r.top), weave);
    }
    c.restore();
  }

  final oval =
      Rect.fromCenter(center: const Offset(32, 22.5), width: 52, height: 9);
  c.drawOval(
    oval,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF8DC8C), Color(0xFFC88E30)],
      ).createShader(oval),
  );
  woven(Path()..addOval(oval));
  c.drawOval(oval, _stroke(edge, 1.1));
  c.drawArc(oval.deflate(1), pi * 1.1, pi * 0.8, false,
      _stroke(const Color(0x80FFF3C8), 0.8));
  final crown = Path()
    ..moveTo(23, 22)
    ..cubicTo(22, 6, 42, 6, 41, 22)
    ..close();
  c.drawPath(
    crown,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [Color(0xFFFBE29A), Color(0xFFD9A443)],
      ).createShader(crown.getBounds()),
  );
  woven(crown);
  _volume(c, crown,
      light: const Color(0x40FFFFFF), shadow: const Color(0x4D6A3E08));
  c.drawPath(crown, _stroke(edge, 1.1));
  const band = Rect.fromLTWH(23.2, 17.4, 17.6, 3.6);
  c.drawRect(
    band,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFE0454F), Color(0xFFA01F2A)],
      ).createShader(band),
  );
  final stitch = Path()..moveTo(23.6, 19.2);
  for (var k = 0; k < 8; k++) {
    stitch.lineTo(24.6 + k * 2.1, k.isEven ? 18.1 : 20.3);
  }
  c.drawPath(stitch, _stroke(const Color(0xFFF2C230), 0.6));
  c.drawCircle(
      const Offset(36, 11.5), 1.2, Paint()..color = const Color(0x80FFFFFF));
  c.restore();
}

/// Chile rojo (la "bomba" del juego): lustroso, con cáliz de hojitas y
/// tallo curvo.
class ChilePainter extends CharacterPainter {
  const ChilePainter(
      {this.outline = defaultOutline, super.face, super.look, super.motion});

  static const defaultOutline = Color(0xFF5A0E0E);

  /// Como personaje ([face]): cara pícara (cejas de enojado, sonrisa con
  /// dientes y bigotazo) y guantes.
  final Color outline;

  static final _body = Path()
    ..moveTo(38, 14)
    ..cubicTo(52, 12, 56, 28, 48, 40)
    ..cubicTo(40, 52, 24, 58, 8, 58)
    ..cubicTo(20, 52, 28, 44, 32, 34)
    ..cubicTo(35, 26, 32, 18, 38, 14)
    ..close();

  static final _cap = Path()
    ..moveTo(30.5, 17)
    ..quadraticBezierTo(32.5, 12, 37, 12.8)
    ..quadraticBezierTo(39.5, 9.2, 43.5, 11)
    ..quadraticBezierTo(47.5, 8.5, 50.5, 12)
    ..quadraticBezierTo(53.5, 13.5, 52, 16.5)
    ..quadraticBezierTo(46, 19.2, 40.5, 18.6)
    ..quadraticBezierTo(35, 19.6, 30.5, 17)
    ..close();

  @override
  void paintFood(Canvas c) {
    if (face) _groundShadow(c, const Offset(27, 57.2), 44, 5.5);
    c.drawPath(
      _body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFFFF5E47), Color(0xFFD8221E), Color(0xFF94101A)],
          stops: [0, 0.5, 1],
        ).createShader(const Rect.fromLTWH(8, 12, 48, 46)),
    );
    _volume(c, _body,
        light: const Color(0x55FFC2A8),
        shadow: const Color(0x8C55040C),
        rim: const Color(0x80FF8C76));
    // Arruguita junto al cáliz.
    c.drawPath(
        Path()
          ..moveTo(49, 17.5)
          ..quadraticBezierTo(51.5, 20, 51, 23.5),
        _stroke(const Color(0x4D5A0408), 0.9));
    c.drawPath(_body, _stroke(outline, 2.1));
    // Brillo lustroso a lo largo del lado iluminado.
    c.drawPath(
      Path()
        ..moveTo(46, 21)
        ..cubicTo(49, 27, 47.5, 33.5, 42.5, 39),
      _stroke(const Color(0xB3FFFFFF), 2.4),
    );
    c.drawPath(
      Path()
        ..moveTo(39.5, 43)
        ..quadraticBezierTo(36.5, 46, 33, 48),
      _stroke(const Color(0x59FFFFFF), 1.6),
    );
    c.drawCircle(const Offset(46.5, 18.5), 1.3,
        Paint()..color = const Color(0xE6FFFFFF));

    // Cáliz de hojitas y tallo curvo.
    c.drawPath(
      _cap,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF7CC64C), Color(0xFF2E7322)],
        ).createShader(const Rect.fromLTWH(30, 8, 24, 12)),
    );
    _volume(c, _cap,
        light: const Color(0x40FFFFFF), shadow: const Color(0x66123A0C));
    c.drawPath(_cap, _stroke(const Color(0xFF1F4A16), 1.5));
    final stem = Path()
      ..moveTo(42, 12)
      ..cubicTo(41.5, 6.5, 46, 3, 53, 3.4);
    c.drawPath(stem, _stroke(const Color(0xFF1F4A16), 4.4));
    c.drawPath(stem, _stroke(const Color(0xFF4F9A34), 2.8));
    c.drawPath(
        Path()
          ..moveTo(43.2, 9)
          ..cubicTo(43.6, 6, 46.5, 4.2, 51, 4.1),
        _stroke(const Color(0x80D6F5A8), 0.9));

    if (!face) return;

    // Cara
    final gaze = _gaze(const Offset(-0.25, 0.2), look);
    _eye(c, const Offset(38.5, 24), 3.5, look: gaze, blink: motion.blink);
    _eye(c, const Offset(46.5, 26.5), 3.5, look: gaze, blink: motion.blink);
    // Cejas de pícaro, más gruesas al centro.
    final brow = Paint()..color = _faceInk;
    c.drawPath(
        Path()
          ..moveTo(34.2, 18.6)
          ..quadraticBezierTo(38, 18.6, 41.4, 21.4)
          ..lineTo(40.8, 22.4)
          ..quadraticBezierTo(37.6, 20.4, 34, 19.8)
          ..close(),
        brow);
    c.drawPath(
        Path()
          ..moveTo(44.3, 22.6)
          ..quadraticBezierTo(47.5, 21, 50.8, 21.6)
          ..lineTo(50.8, 22.8)
          ..quadraticBezierTo(47.6, 22.6, 44.8, 23.8)
          ..close(),
        brow);
    // Sonrisa con dientes.
    // Bigotazo bajo los ojos y, debajo, la sonrisa con dientes; todo
    // inclinado como la cara.
    c.save();
    c.translate(0.8, 3.6);
    final grin = Path()
      ..moveTo(37.6, 29.4)
      ..quadraticBezierTo(42.4, 31.2, 47.2, 30.8)
      ..quadraticBezierTo(43, 37, 37.6, 29.4)
      ..close();
    c.drawPath(grin, Paint()..color = const Color(0xFF4A0A0E));
    c.save();
    c.clipPath(grin);
    c.drawRect(
        const Rect.fromLTWH(35, 28, 15, 3.2), Paint()..color = Colors.white);
    c.drawOval(
        Rect.fromCenter(
            center: const Offset(42.4, 34.8), width: 5, height: 3.4),
        Paint()..color = const Color(0xFFE86A7A));
    c.restore();
    c.drawPath(grin, _stroke(_faceInk, 1));
    c.restore();
    _mustache(c, const Offset(42.6, 29.6), 0.62, 0.24);

    // Guantes
    _arm(c, const Offset(31, 42), const Offset(22, 39), 3.4, -0.7, motion);
    _arm(c, const Offset(52, 42), const Offset(58, 37), 3.4, 0.6, motion);
  }

  @override
  bool shouldRepaint(covariant ChilePainter oldDelegate) =>
      oldDelegate.outline != outline || super.shouldRepaint(oldDelegate);
}

/// Frijol (valor 1), parado, lustroso. Como personaje lleva máscara de
/// luchador, cara y guantes.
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

  /// Como personaje se dibuja más grande, para que se vea del tamaño de
  /// los demás.
  static const _faceScale = 1.18;

  static Matrix4 _placed(Offset center, double k) => Matrix4.identity()
    ..translateByDouble(center.dx, center.dy, 0, 1)
    ..rotateZ(pi / 2)
    ..scaleByDouble(k, k, 1, 1)
    ..translateByDouble(-33, -31, 0, 1);

  static Path _bodyPath(Offset center, double k) =>
      _kidney.transform(_placed(center, k).storage);

  void _body(Canvas c, Offset center, double k, {required bool hilum}) {
    final body = _bodyPath(center, k);
    final b = body.getBounds();
    c.drawPath(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFFBF7A47), Color(0xFF7E3C23), Color(0xFF4A1F12)],
          stops: [0, 0.5, 1],
        ).createShader(b),
    );
    // Moteado suave del frijol bayo.
    c.save();
    c.clipPath(body);
    final mottle = Paint()..color = const Color(0x1FFFE0B8);
    for (final (fx, fy, w, h) in [
      (0.3, 0.25, 0.22, 0.08),
      (0.62, 0.5, 0.18, 0.07),
      (0.4, 0.72, 0.24, 0.07),
      (0.7, 0.2, 0.12, 0.05),
    ]) {
      c.drawOval(
          Rect.fromCenter(
              center: Offset(b.left + b.width * fx, b.top + b.height * fy),
              width: b.width * w * 2,
              height: b.height * h * 2),
          mottle);
    }
    c.restore();
    _volume(c, body,
        light: const Color(0x4DFFD9B0),
        shadow: const Color(0x99260C04),
        rim: const Color(0x66E89A6A),
        rimWidth: 1.4);
    c.drawPath(body, _stroke(const Color(0xFF2B1006), 1.7));
    // Brillo lustroso arriba a la derecha.
    _sparkle(c, Offset(b.right - b.width * 0.3, b.top + b.height * 0.17),
        b.width * 0.26, b.height * 0.07, -0.9,
        alpha: 0.5);
    if (hilum) {
      final m = _placed(center, k);
      final a = MatrixUtils.transformPoint(m, const Offset(27, 41));
      final z = MatrixUtils.transformPoint(m, const Offset(33, 39.5));
      c.drawLine(a, z, _stroke(const Color(0xE6FFF4E0), 2.6));
    }
  }

  @override
  void paintFood(Canvas c) {
    if (!face) {
      _body(c, const Offset(32, 32), 0.85, hilum: true);
      return;
    }
    _groundShadow(c, const Offset(32, 58.5), 40, 6.5);
    // Más grande que el dibujo base, desde la base (los pies no se mueven).
    c.save();
    c.translate(32, 59);
    c.scale(_faceScale);
    c.translate(-32, -59);
    _body(c, const Offset(32, 42), 0.72, hilum: false);
    // Máscara de luchador (la boca queda descubierta).
    _luchadorMask(c, _bodyPath(const Offset(32, 42), 0.72));

    // Guantes
    _arm(c, const Offset(20, 47), const Offset(11, 44), 3.4, -0.5, motion);
    _arm(c, const Offset(44, 44), const Offset(53, 37), 3.4, 0.5, motion);

    // Cara
    final gaze = _gaze(const Offset(0.2, 0.15), look);
    _eye(c, const Offset(27, 34.5), 3.7, look: gaze, blink: motion.blink);
    _eye(c, const Offset(37, 34.5), 3.7, look: gaze, blink: motion.blink);
    _smile(c, const Offset(32, 42), 6.6, const Color(0xFF2B1006), 1.9);
    c.restore();
  }
}

/// Elote (valor 2): granos uno por uno con su brillo, en una mazorca
/// redonda, y hojas con nervaduras. Como personaje lleva chaquetilla de
/// mariachi.
class CornPainter extends CharacterPainter {
  const CornPainter({super.face, super.look, super.motion});

  /// La luz de arriba a la derecha, vista desde la mazorca girada.
  static const _light = Alignment(0.13, -0.84);
  static const _shadow = Alignment(-0.13, 0.84);

  @override
  void paintFood(Canvas c) {
    if (face) _groundShadow(c, const Offset(19, 55.5), 30, 5.5);
    c.save();
    c.translate(32, 32);
    c.rotate(pi / 5);

    // Mazorca
    final cob = RRect.fromRectAndRadius(
        Rect.fromCenter(center: const Offset(0, -4), width: 20, height: 46),
        const Radius.circular(10));
    c.drawRRect(cob, Paint()..color = const Color(0xFFE9A916));
    // Granos: en columnas que se angostan hacia las orillas (se ve redonda).
    c.save();
    c.clipRRect(cob);
    for (var row = 0; row < 9; row++) {
      final y = -25.0 + row * 5.1;
      final shift = row.isEven ? 0.0 : 1.2;
      for (final x in const [-6.9, -2.3, 2.3, 6.9]) {
        final px = x + shift;
        final squeeze = 1 - (px.abs() / 10).clamp(0.0, 1.0) * 0.45;
        final k = Rect.fromCenter(
            center: Offset(px, y), width: 4.3 * squeeze, height: 4.5);
        c.drawRRect(
          RRect.fromRectAndRadius(k, const Radius.circular(1.7)),
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Color(0xFFFFEE9E), Color(0xFFF2B21C)],
            ).createShader(k),
        );
        c.drawCircle(k.topRight + Offset(-k.width * 0.32, k.height * 0.28),
            0.7 * squeeze, Paint()..color = const Color(0xB3FFFFFF));
      }
    }
    // Redondez: orillas oscuras y una franja de luz.
    c.drawRect(
      cob.outerRect,
      Paint()
        ..shader = const LinearGradient(
          colors: [
            Color(0x66804A00),
            Color(0x00804A00),
            Color(0x33FFFFFF),
            Color(0x00FFFFFF),
            Color(0x59804A00),
          ],
          stops: [0, 0.35, 0.6, 0.75, 1],
        ).createShader(cob.outerRect),
    );
    c.restore();
    _volume(c, Path()..addRRect(cob),
        light: const Color(0x33FFFFFF),
        shadow: const Color(0x4D6A3A00),
        lightAt: _light,
        shadowAt: _shadow);
    c.drawRRect(cob, _stroke(const Color(0xFF8A5A06), 1.6));

    // Pelos del elote, arriba.
    for (final (dx, bend, color) in [
      (-2.0, -5.0, const Color(0xFFC8902A)),
      (0.0, 1.0, const Color(0xFFE8C060)),
      (2.0, 5.0, const Color(0xFFB07A22)),
    ]) {
      c.drawPath(
          Path()
            ..moveTo(dx, -26)
            ..quadraticBezierTo(dx + bend * 0.4, -31, dx + bend, -33),
          _stroke(color, 1));
    }

    // Hojas con nervaduras.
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
    for (final (p, s) in [(left, -1.0), (right, 1.0)]) {
      c.drawPath(
        p,
        Paint()
          ..shader = LinearGradient(
            begin: s < 0 ? Alignment.topLeft : Alignment.topRight,
            end: s < 0 ? Alignment.bottomRight : Alignment.bottomLeft,
            colors: const [Color(0xFF8FD15A), Color(0xFF3B7A26)],
          ).createShader(p.getBounds()),
      );
      _volume(c, p,
          light: const Color(0x33FFFFFF),
          shadow: const Color(0x591A4A10),
          lightAt: _light,
          shadowAt: _shadow);
      final vein = _stroke(const Color(0x99C6EC94), 0.6);
      for (final t in [0.35, 0.65]) {
        c.drawPath(
            Path()
              ..moveTo(s * 1.5, 26)
              ..quadraticBezierTo(
                  s * (13 * t + 2), 18, s * (11 * t + 1), 3 + 6 * t),
            vein);
      }
      c.drawPath(p, _stroke(const Color(0xFF24521A), 1.3));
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
      c.drawPath(
        jacket,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF3A3A4C), Color(0xFF14141C)],
          ).createShader(jacket.getBounds()),
      );
      _volume(c, jacket,
          light: const Color(0x26FFFFFF),
          shadow: const Color(0x40000000),
          rim: const Color(0x4D8A8AB0),
          lightAt: _light,
          shadowAt: _shadow);
      c.drawPath(jacket, _stroke(gold, 0.9));
      final shirt = Path()
        ..moveTo(-4, -1)
        ..lineTo(4, -1)
        ..lineTo(0, 9)
        ..close();
      c.drawPath(
        shirt,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white, Color(0xFFD9DCE8)],
          ).createShader(shirt.getBounds()),
      );
      for (final y in [3.0, 7.0, 11.0]) {
        for (final x in [-6.5, 6.5]) {
          c.drawCircle(
              Offset(x, y), 1.15, Paint()..color = const Color(0xFFB8902A));
          c.drawCircle(Offset(x + 0.3, y - 0.3), 0.6, Paint()..color = gold);
        }
      }
      final curl = _stroke(gold, 0.8);
      for (final dx in [-9.0, 9.0]) {
        c.drawArc(Rect.fromCenter(center: Offset(dx, 3), width: 4, height: 4),
            0, pi * 1.5, false, curl);
        c.drawArc(Rect.fromCenter(center: Offset(dx, 9), width: 3, height: 3),
            pi, pi * 1.5, false, curl);
      }
      for (final s in [-1.0, 1.0]) {
        final wing = Path()
          ..moveTo(0, -0.5)
          ..lineTo(s * 5.2, -3.2)
          ..quadraticBezierTo(s * 6, -0.5, s * 5.2, 2.2)
          ..close();
        c.drawPath(
          wing,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFE5474F), Color(0xFF9A1C26)],
            ).createShader(wing.getBounds()),
        );
        c.drawPath(wing, _stroke(const Color(0xFF5A0E14), 0.5));
      }
      c.drawCircle(
          const Offset(0, -0.5), 1.4, Paint()..color = const Color(0xFFB8262F));

      // Cara (se inclina con la mazorca).
      // La mazorca está girada: la mirada se gira al revés para que apunte
      // bien en pantalla.
      final gaze = _gaze(const Offset(0.2, 0.15), _rotate(look, -pi / 5));
      _eye(c, const Offset(-4.6, -13), 3.8, look: gaze, blink: motion.blink);
      _eye(c, const Offset(4.6, -13), 3.8, look: gaze, blink: motion.blink);
      _blush(c, const Offset(-7.4, -7.5), 2);
      _blush(c, const Offset(7.4, -7.5), 2);
      _smile(c, const Offset(0, -7.8), 6.2, const Color(0xFF6A3A06), 1.8);

      // Guantes a los lados de la chaquetilla.
      _arm(c, const Offset(-12, 3), const Offset(-17, -4), 3.4, -0.4, motion,
          tilt: pi / 10);
      _arm(c, const Offset(12, 3), const Offset(17, -4), 3.4, 0.4, motion,
          tilt: pi / 10);
    }
    c.restore();
  }
}

/// Medio aguacate (valor 3): cáscara rugosa, pulpa de amarillo a verde y
/// hueso lustroso. Como personaje lleva sombrero de paja y guantes.
class AvocadoPainter extends CharacterPainter {
  const AvocadoPainter({super.face, super.look, super.motion});

  static final _outer = Path()
    ..moveTo(32, 5)
    ..cubicTo(42, 5, 44, 18, 48, 28)
    ..cubicTo(57, 44, 49, 60, 32, 60)
    ..cubicTo(15, 60, 7, 44, 16, 28)
    ..cubicTo(20, 18, 22, 5, 32, 5)
    ..close();

  /// La silueta del personaje (encogida para dejar lugar a los guantes).
  static final _scaledOuter = _outer.transform((Matrix4.identity()
        ..translateByDouble(32, 34, 0, 1)
        ..scaleByDouble(0.8, 0.8, 1, 1)
        ..translateByDouble(-32, -34, 0, 1))
      .storage);

  /// La pulpa: la misma silueta, más chica.
  static final _flesh = _outer.transform((Matrix4.identity()
        ..translateByDouble(32, 36, 0, 1)
        ..scaleByDouble(0.8, 0.8, 1, 1)
        ..translateByDouble(-32, -36, 0, 1))
      .storage);

  @override
  void paintFood(Canvas c) {
    if (face) _groundShadow(c, const Offset(32, 55), 36, 6);
    // Como personaje se encoge un poco para dejar lugar a los guantes.
    if (face) {
      c.save();
      c.translate(32, 34);
      c.scale(0.8);
      c.translate(-32, -34);
    }
    // Cáscara
    c.drawPath(
      _outer,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF4F8F2F), Color(0xFF2C5A1A), Color(0xFF16360C)],
          stops: [0, 0.5, 1],
        ).createShader(const Rect.fromLTWH(7, 5, 50, 55)),
    );
    c.save();
    c.clipPath(_outer);
    final pebble = Paint()..color = const Color(0x26C8F08A);
    for (var k = 0; k < 46; k++) {
      final x = 8 + (k * 37 % 48).toDouble();
      final y = 6 + (k * 53 % 54).toDouble();
      c.drawCircle(Offset(x, y), 0.6 + (k % 3) * 0.25, pebble);
    }
    c.restore();
    _volume(c, _outer,
        light: const Color(0x4DD8FFA0),
        shadow: const Color(0x80081A04),
        rim: const Color(0x667FB54C));
    c.drawPath(_outer, _stroke(const Color(0xFF10260A), 1.8));

    // Pulpa: amarilla junto al hueso y verde hacia la cáscara.
    c.drawPath(
      _flesh,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, 0.2),
          radius: 0.75,
          colors: [Color(0xFFFAF4B8), Color(0xFFE2EC8C), Color(0xFFA9CF58)],
          stops: [0, 0.55, 1],
        ).createShader(const Rect.fromLTWH(11, 9, 42, 44)),
    );
    c.save();
    c.clipPath(_flesh);
    c.drawPath(_flesh, _stroke(const Color(0x8C7FB040), 3.2));
    c.restore();
    _volume(c, _flesh,
        light: const Color(0x33FFFFFF), shadow: const Color(0x1F2A4A0A));
    c.drawPath(_flesh, _stroke(const Color(0xFF6E9A34), 0.8));

    // Hueso con su sombra sobre la pulpa.
    final pitShadow =
        Rect.fromCenter(center: const Offset(31, 42.6), width: 21, height: 20);
    c.drawOval(
        pitShadow,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0x40394A0A), Color(0x00394A0A)],
          ).createShader(pitShadow));
    final pit = Rect.fromCircle(center: const Offset(32, 40), radius: 9.5);
    c.drawOval(
      pit,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0.35, -0.4),
          radius: 0.95,
          colors: [Color(0xFFC98A58), Color(0xFF8B5A2B), Color(0xFF4E2C12)],
          stops: [0, 0.5, 1],
        ).createShader(pit),
    );
    c.drawOval(pit, _stroke(const Color(0xFF41230E), 1.2));
    c.drawArc(pit.deflate(1.2), pi * 0.55, pi * 0.8, false,
        _stroke(const Color(0x40FFD2A8), 1));
    _sparkle(c, const Offset(35, 35.5), 5.4, 3, -0.6, alpha: 0.5);

    if (!face) return;

    // Cara en la pulpa, arriba del hueso.
    final gaze = _gaze(const Offset(0.2, 0.15), look);
    _eye(c, const Offset(26.5, 22.5), 4, look: gaze, blink: motion.blink);
    _eye(c, const Offset(37.5, 22.5), 4, look: gaze, blink: motion.blink);
    _blush(c, const Offset(21.2, 28), 2.3);
    _blush(c, const Offset(42.8, 28), 2.3);
    _smile(c, const Offset(32, 27.6), 7.2, const Color(0xFF3E5A14), 2);
    c.restore();

    // Sombrero de paja sobre la punta (fuera de la escala del cuerpo).
    _sombrero(c, const Offset(32, 13.2), 0.8, shadowOn: _scaledOuter);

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
