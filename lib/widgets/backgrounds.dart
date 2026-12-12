import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../palette.dart';
import 'food_painters.dart';

/// Fondos que se pueden elegir para la pantalla de juego.
enum GameBackdrop { classic, papelPicado, talavera, picor, mercado, lluvia }

extension GameBackdropInfo on GameBackdrop {
  String get title => switch (this) {
        GameBackdrop.classic => 'Clásico',
        GameBackdrop.papelPicado => 'Papel picado',
        GameBackdrop.talavera => 'Talavera',
        GameBackdrop.picor => 'El picor del nivel',
        GameBackdrop.mercado => 'Mercado de noche',
        GameBackdrop.lluvia => 'Lluvia de ingredientes',
      };

  String get description => switch (this) {
        GameBackdrop.classic => 'Fondo liso, sin movimiento.',
        GameBackdrop.papelPicado =>
          'Banderitas que se mecen con el viento; al ganar se sacuden.',
        GameBackdrop.talavera =>
          'Azulejos azul cobalto que avanzan lento en diagonal.',
        GameBackdrop.picor =>
          'Se calienta con el nivel: de amarillo maíz a rojo chile.',
        GameBackdrop.mercado =>
          'Focos de feria que parpadean y vapor de los puestos.',
        GameBackdrop.lluvia =>
          'Ingredientes que caen despacio; al perder, solo chiles.',
      };

  /// Si los paneles y textos deben ir en tono oscuro sobre este fondo.
  bool darkTone(int level) => switch (this) {
        GameBackdrop.classic => false,
        GameBackdrop.papelPicado => false,
        GameBackdrop.talavera => false,
        GameBackdrop.picor => level >= 4,
        GameBackdrop.mercado => true,
        GameBackdrop.lluvia => true,
      };

  /// Fondo guardado; si no hay ninguno, el papel picado.
  static GameBackdrop fromName(String? name) =>
      GameBackdrop.values.firstWhere((b) => b.name == name,
          orElse: () => GameBackdrop.papelPicado);
}

/// Estado del juego al que reacciona el fondo.
enum BackdropMood { playing, won, lost }

/// Reloj compartido por el fondo: un solo Ticker lo avanza y el pintor lo
/// lee al dibujar (sin reconstruir widgets).
class BackdropClock extends ChangeNotifier {
  BackdropClock({this.t = 0, this.level = 1});

  /// Segundos transcurridos.
  double t;

  /// Nivel mostrado, animado suavemente hacia el nivel real.
  double level;
  BackdropMood mood = BackdropMood.playing;

  /// Momento [t] en que cambió [mood].
  double moodAt = 0;

  /// Si el reloj avanza (falso con "reducir movimiento").
  bool animating = false;

  void notify() => notifyListeners();
}

/// Pseudoaleatorio fijo en [0, 1) para el elemento [i] y la semilla [seed].
double _hash(int i, int seed) {
  final v = sin(i * 127.1 + seed * 311.7) * 43758.5453;
  return v - v.floorToDouble();
}

/// Pintor del fondo [style], o null para el clásico.
CustomPainter? backdropPainter(
    GameBackdrop style, BackdropClock clock, double dpr) {
  return switch (style) {
    GameBackdrop.classic => null,
    GameBackdrop.papelPicado => _PapelPicadoPainter(clock),
    GameBackdrop.talavera => _TalaveraPainter(clock, dpr),
    GameBackdrop.picor => _PicorPainter(clock),
    GameBackdrop.mercado => _MercadoPainter(clock),
    GameBackdrop.lluvia => _LluviaPainter(clock, dpr),
  };
}

/// Fondo animado detrás de [child]. Un solo Ticker para todo el fondo,
/// dentro de un RepaintBoundary para no redibujar el tablero; quieto con
/// "reducir movimiento".
class GameBackground extends StatefulWidget {
  const GameBackground({
    super.key,
    required this.style,
    required this.level,
    required this.mood,
    required this.child,
  });

  final GameBackdrop style;
  final int level;
  final BackdropMood mood;
  final Widget child;

  @override
  State<GameBackground> createState() => _GameBackgroundState();
}

class _GameBackgroundState extends State<GameBackground>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onTick);
  late final BackdropClock _clock =
      BackdropClock(level: widget.level.toDouble())..mood = widget.mood;
  Duration _last = Duration.zero;

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    _clock.t += dt;
    _clock.level += (widget.level - _clock.level) * min(1.0, dt * 2.5);
    _clock.notify();
  }

  void _sync() {
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final active = widget.style != GameBackdrop.classic && !reduce;
    _clock.animating = active;
    if (active && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    } else if (!active && _ticker.isActive) {
      _ticker.stop();
    }
    if (!active) {
      _clock.level = widget.level.toDouble();
      _clock.notify();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant GameBackground old) {
    super.didUpdateWidget(old);
    if (widget.mood != old.mood) {
      _clock.mood = widget.mood;
      _clock.moodAt = _clock.t;
      _clock.notify();
    }
    // Subir o bajar un nivel jugando se anima; cualquier otro salto (abrir la
    // app, empezar de cero) va directo al color correcto.
    if ((widget.level - old.level).abs() != 1) {
      _clock.level = widget.level.toDouble();
      _clock.notify();
    }
    _sync();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final painter = backdropPainter(
        widget.style, _clock, MediaQuery.devicePixelRatioOf(context));
    return Stack(
      children: [
        if (painter != null)
          Positioned.fill(
            child: RepaintBoundary(child: CustomPaint(painter: painter)),
          ),
        widget.child,
      ],
    );
  }
}

/// Miniatura de un fondo para el menú: lo dibuja en un lienzo virtual de
/// 300 de ancho y lo reduce, para que se vea igual que en pantalla.
class BackdropThumbnail extends StatefulWidget {
  const BackdropThumbnail({super.key, required this.style});

  final GameBackdrop style;

  @override
  State<BackdropThumbnail> createState() => _BackdropThumbnailState();
}

class _BackdropThumbnailState extends State<BackdropThumbnail> {
  final _clock = BackdropClock(t: 2.4, level: 6);

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inner = backdropPainter(
        widget.style, _clock, MediaQuery.devicePixelRatioOf(context));
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: inner == null
          ? ColoredBox(color: Pal.page(context))
          : CustomPaint(painter: _ScaledPainter(inner)),
    );
  }
}

class _ScaledPainter extends CustomPainter {
  _ScaledPainter(this.inner);

  final CustomPainter inner;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 300;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(k);
    inner.paint(canvas, size / k);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ScaledPainter old) => false;
}

abstract class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.clock) : super(repaint: clock);

  final BackdropClock clock;

  @override
  bool shouldRepaint(covariant _BackdropPainter old) =>
      old.runtimeType != runtimeType || old.clock != clock;
}

// ---------------------------------------------------------------------------
// 1. Papel picado ondeando
// ---------------------------------------------------------------------------

class _PapelPicadoPainter extends _BackdropPainter {
  _PapelPicadoPainter(super.clock);

  static const _top = Color(0xFFE4007C);
  static const _bottom = Color(0xFFB8006A);
  static const _flags = [
    Color(0xFFFFD23F), // amarillo
    Color(0xFF3FB950), // verde
    Color(0xFF8E44AD), // morado
    Color(0xFFFF8C1A), // naranja
    Color(0xFF00A6A6), // turquesa
  ];

  @override
  void paint(Canvas c, Size size) {
    final rect = Offset.zero & size;
    c.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_top, _bottom],
        ).createShader(rect),
    );

    final t = clock.t;
    final since = t - clock.moodAt;
    final shake = clock.mood == BackdropMood.won
        ? (clock.animating ? min(1.0, since / 0.6) : 1.0)
        : 0.0;

    const fw = 40.0, fh = 50.0, gap = 7.0;
    final rows = [0.03, 0.36, 0.69];
    for (var r = 0; r < rows.length; r++) {
      final y0 = size.height * rows[r];
      const sag = 16.0;
      double ropeY(double s) => y0 + 4 * sag * s * (1 - s);

      c.drawPath(
        Path()
          ..moveTo(-10, y0)
          ..quadraticBezierTo(
              size.width / 2, y0 + 2 * sag, size.width + 10, y0),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0x99FFFFFF),
      );

      final step = fw + gap;
      final n = (size.width / step).ceil() + 1;
      final start = (r * 19.0) % step - fw / 2;
      for (var i = 0; i < n; i++) {
        final x = start + i * step;
        final s = ((x + 10) / (size.width + 20)).clamp(0.0, 1.0);
        final y = ropeY(s);
        final angle = (0.06 + 0.32 * shake) *
            sin(t * (1.1 + 2.8 * shake) + i * 0.7 + r * 1.3);
        final color = _flags[(i + r * 2) % _flags.length];
        final hole = Color.lerp(_top, _bottom, (y + fh / 2) / size.height)!;
        c.save();
        c.translate(x, y);
        c.rotate(angle);
        _flag(c, fw, fh, color, hole);
        c.restore();
      }
    }
  }

  /// Banderita colgando desde (0, 0), con recortes del color del fondo.
  void _flag(Canvas c, double w, double h, Color color, Color hole) {
    final path = Path()
      ..moveTo(-w / 2, 0)
      ..lineTo(w / 2, 0)
      ..lineTo(w / 2, h - 6);
    const teeth = 6;
    for (var k = 1; k <= teeth; k++) {
      final x = w / 2 - k * w / teeth;
      path.lineTo(x + w / teeth / 2, k.isOdd ? h : h - 6);
      path.lineTo(x, h - 6);
    }
    path.close();
    c.drawPath(path, Paint()..color = color.withValues(alpha: 0.92));
    // Doblez sobre el cordón.
    c.drawRect(Rect.fromLTWH(-w / 2, 0, w, 4),
        Paint()..color = Colors.black.withValues(alpha: 0.12));

    final cut = Paint()..color = hole;
    // Flor central.
    final ctr = Offset(0, h * 0.48);
    c.drawCircle(ctr, 3.5, cut);
    for (var k = 0; k < 6; k++) {
      final a = k * pi / 3;
      c.drawCircle(ctr + Offset(cos(a), sin(a)) * 8, 2.6, cut);
    }
    // Rombos arriba.
    for (final dx in [-w * 0.3, w * 0.3]) {
      c.drawPath(
        Path()
          ..moveTo(dx, 9)
          ..lineTo(dx + 3.5, 13)
          ..lineTo(dx, 17)
          ..lineTo(dx - 3.5, 13)
          ..close(),
        cut,
      );
    }
    // Fila de puntitos abajo.
    for (var k = -2; k <= 2; k++) {
      c.drawCircle(Offset(k * w * 0.16, h - 12), 1.6, cut);
    }
  }
}

// ---------------------------------------------------------------------------
// 2. Talavera que se desliza
// ---------------------------------------------------------------------------

class _TalaveraPainter extends _BackdropPainter {
  _TalaveraPainter(super.clock, this.dpr);

  final double dpr;
  static const _tileSize = 64.0;
  static const _bone = Color(0xFFF6F1E7);
  static const _cobalt = Color(0xFF1F3A93);
  static const _cobaltLight = Color(0xFF4A6BC4);
  static final Map<double, ui.Image> _cache = {};

  /// El azulejo se dibuja una sola vez como imagen y luego solo se repite.
  static ui.Image _tile(double dpr) => _cache.putIfAbsent(dpr, () {
        final rec = ui.PictureRecorder();
        final c = Canvas(rec)..scale(dpr);
        _paintTile(c, _tileSize);
        final px = (_tileSize * dpr).round();
        return rec.endRecording().toImageSync(px, px);
      });

  static void _paintTile(Canvas c, double s) {
    c.clipRect(Rect.fromLTWH(0, 0, s, s));
    c.drawRect(Rect.fromLTWH(0, 0, s, s), Paint()..color = _bone);
    final cobalt = Paint()..color = _cobalt;
    final light = Paint()..color = _cobaltLight;
    final bone = Paint()..color = _bone;

    // Cuartos de círculo en las esquinas: al juntarse forman círculos.
    for (final p in [
      Offset.zero,
      Offset(s, 0),
      Offset(0, s),
      Offset(s, s),
    ]) {
      c.drawCircle(p, s * 0.22, cobalt);
      c.drawCircle(p, s * 0.14, bone);
      c.drawCircle(p, s * 0.07, light);
    }
    // Medios rombos en los bordes: al juntarse forman rombos.
    for (final p in [
      Offset(s / 2, 0),
      Offset(s / 2, s),
      Offset(0, s / 2),
      Offset(s, s / 2),
    ]) {
      c.drawPath(
        Path()
          ..moveTo(p.dx, p.dy - s * 0.08)
          ..lineTo(p.dx + s * 0.08, p.dy)
          ..lineTo(p.dx, p.dy + s * 0.08)
          ..lineTo(p.dx - s * 0.08, p.dy)
          ..close(),
        light,
      );
    }
    // Flor central de 8 pétalos.
    final ctr = Offset(s / 2, s / 2);
    for (var k = 0; k < 8; k++) {
      c.save();
      c.translate(ctr.dx, ctr.dy);
      c.rotate(k * pi / 4);
      c.drawOval(
          Rect.fromCenter(
              center: Offset(0, -s * 0.15), width: s * 0.1, height: s * 0.2),
          cobalt);
      c.drawOval(
          Rect.fromCenter(
              center: Offset(0, -s * 0.15), width: s * 0.04, height: s * 0.1),
          light);
      c.restore();
    }
    c.drawCircle(ctr, s * 0.075, bone);
    c.drawCircle(
        ctr,
        s * 0.075,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.025
          ..color = _cobalt);
    c.drawCircle(ctr, s * 0.03, cobalt);
  }

  @override
  void paint(Canvas c, Size size) {
    final img = _tile(dpr);
    final off = (clock.t * 9) % _tileSize;
    final m = Matrix4.identity()
      ..translateByDouble(off, off, 0, 1)
      ..scaleByDouble(1 / dpr, 1 / dpr, 1, 1);
    c.drawRect(
      Offset.zero & size,
      Paint()
        ..shader =
            ImageShader(img, TileMode.repeated, TileMode.repeated, m.storage)
        ..filterQuality = FilterQuality.medium,
    );
  }
}

// ---------------------------------------------------------------------------
// 3. El picor del nivel
// ---------------------------------------------------------------------------

class _PicorPainter extends _BackdropPainter {
  _PicorPainter(super.clock);

  static const _corn = Color(0xFFF2C14E);
  static const _orange = Color(0xFFE8743B);
  static const _chile = Color(0xFFB3202A);

  static Color _base(double lv) => lv <= 4
      ? Color.lerp(_corn, _orange, (lv - 1) / 3)!
      : Color.lerp(_orange, _chile, (lv - 4) / 4)!;

  @override
  void paint(Canvas c, Size size) {
    final t = clock.t;
    final lv = clock.level.clamp(1.0, 8.0);
    final base = _base(lv);
    final breath = 0.5 + 0.5 * sin(t * 0.5);
    final rect = Offset.zero & size;

    // Degradado que "respira".
    c.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(base, Colors.white, 0.16 + 0.06 * breath)!,
            base,
            Color.lerp(base, Colors.black, 0.24 - 0.06 * breath)!,
          ],
          stops: [0, 0.45 + 0.08 * sin(t * 0.37), 1],
        ).createShader(rect),
    );

    // Brillo de brasa abajo en niveles altos.
    if (lv > 5) {
      final glow = Rect.fromCircle(
          center: Offset(size.width / 2, size.height + 40),
          radius: size.width * 0.95);
      c.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(colors: [
            const Color(0xFFFF7A1A)
                .withValues(alpha: 0.4 * (lv - 5) / 3 * (0.8 + 0.2 * breath)),
            const Color(0x00FF7A1A),
          ]).createShader(glow),
      );
    }

    // Chispitas que suben desde abajo (desde el nivel 4).
    final n = lv >= 4 ? ((lv - 3) * 5).round() : 0;
    final rise = size.height * 0.65;
    for (var i = 0; i < n; i++) {
      final speed = 30 + 40 * _hash(i, 1);
      final period = rise / speed;
      final local = ((t + _hash(i, 2) * period) % period) / period;
      final x = size.width * _hash(i, 3) + sin(t * 1.3 + i) * 12;
      final y = size.height - local * rise;
      final a = (1 - local) * 0.8;
      final r = 1.5 + 2 * _hash(i, 4);
      c.drawCircle(
        Offset(x, y),
        r * 2.2,
        Paint()
          ..color = const Color(0xFFFFB347).withValues(alpha: a * 0.6)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      c.drawCircle(Offset(x, y), r,
          Paint()..color = const Color(0xFFFFF2C2).withValues(alpha: a));
    }

    // Destello rojo una vez al tocar un chile.
    if (clock.mood == BackdropMood.lost && clock.animating) {
      final dt = t - clock.moodAt;
      if (dt < 0.9) {
        c.drawRect(
            rect,
            Paint()
              ..color = const Color(0xFFFF1A1A)
                  .withValues(alpha: 0.45 * (1 - dt / 0.9)));
      }
    }
  }
}

// ---------------------------------------------------------------------------
// 4. Mercado de noche con luces de feria
// ---------------------------------------------------------------------------

class _MercadoPainter extends _BackdropPainter {
  _MercadoPainter(super.clock);

  static const _bulbs = [
    Color(0xFFFF4D4D),
    Color(0xFFFFD23F),
    Color(0xFF3FD17A),
    Color(0xFF4DA3FF),
    Color(0xFFFF5FD2),
    Color(0xFFFF9A3C),
  ];
  static const _silhouette = Color(0xFF1A0B2E);

  @override
  void paint(Canvas c, Size size) {
    final t = clock.t;
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    final won = clock.mood == BackdropMood.won;

    c.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1A0C2E), Color(0xFF2B1747), Color(0xFF3A1F5C)],
          stops: [0, 0.5, 1],
        ).createShader(rect),
    );

    // Estrellas tenues.
    for (var i = 0; i < 30; i++) {
      final a = 0.12 + 0.18 * (0.5 + 0.5 * sin(t * (0.6 + _hash(i, 9)) + i));
      c.drawCircle(Offset(w * _hash(i, 7), h * 0.75 * _hash(i, 8)), 1.1,
          Paint()..color = Colors.white.withValues(alpha: a));
    }

    // Guirnaldas de focos.
    var bulb = 0;
    // Una guirnalda en el borde de arriba y otra sobre los puestos, donde el
    // contenido del juego no las tapa.
    for (final (y0, sag) in [(6.0, 14.0), (h * 0.74, 22.0)]) {
      c.drawPath(
        Path()
          ..moveTo(-10, y0)
          ..quadraticBezierTo(w / 2, y0 + 2 * sag, w + 10, y0),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = const Color(0xCC120822),
      );
      final n = (w / 30).ceil();
      for (var i = 0; i < n; i++, bulb++) {
        final s = (i + 0.5) / n;
        final p = Offset(-10 + s * (w + 20), y0 + 4 * sag * s * (1 - s) + 6);
        var on = 0.55 +
            0.45 *
                (0.5 +
                    0.5 *
                        sin(t * (1.3 + _hash(bulb, 1) * 1.7) +
                            _hash(bulb, 2) * 2 * pi));
        if (sin(t * 0.7 + bulb * 1.9) > 0.97) on *= 0.3; // parpadeo
        if (won) on = 1;
        final color = _bulbs[bulb % _bulbs.length];
        c.drawLine(
            p - const Offset(0, 6),
            p,
            Paint()
              ..color = const Color(0xCC120822)
              ..strokeWidth = 1.5);
        c.drawCircle(
          p,
          won ? 13 : 10,
          Paint()
            ..color = color.withValues(alpha: 0.45 * on)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
        );
        c.drawCircle(
            p,
            3.6,
            Paint()
              ..color = Color.lerp(color, Colors.white, 0.5 * on)!
                  .withValues(alpha: 0.4 + 0.6 * on));
      }
    }

    // Siluetas de puestos de mercado abajo.
    final baseY = h * 0.84;
    final stalls = <double>[];
    final stall = Paint()..color = _silhouette.withValues(alpha: 0.85);
    for (var k = 0, x = -20.0; x < w; k++, x += 110) {
      stalls.add(x);
      final lift = 10 * _hash(k, 5);
      final top = baseY + 18 - lift;
      // Techo con toldo festoneado.
      final roof = Path()
        ..moveTo(x - 6, top)
        ..lineTo(x + 45, top - 26)
        ..lineTo(x + 96, top);
      for (var j = 0; j < 6; j++) {
        final sx = x + 96 - j * 17;
        roof.quadraticBezierTo(sx - 8.5, top + 9, sx - 17, top);
      }
      roof.close();
      c.drawPath(roof, stall);
      c.drawRect(Rect.fromLTWH(x + 4, top + 10, 4, h - top), stall);
      c.drawRect(Rect.fromLTWH(x + 82, top + 10, 4, h - top), stall);
      c.drawRect(Rect.fromLTWH(x - 2, top + 40, 94, h - top - 40), stall);
      // Ollas en el mostrador.
      c.drawOval(Rect.fromLTWH(x + 14, top + 26, 26, 16), stall);
      c.drawOval(Rect.fromLTWH(x + 50, top + 22, 30, 20), stall);
    }

    // Vapor que sube de vez en cuando desde los puestos.
    for (var k = 0; k < 4; k++) {
      final local = ((t + k * 1.75) % 7) / 7;
      final sx = stalls[k % stalls.length] + 45;
      final x = sx + sin(local * 6 + k) * 10;
      final y = baseY + 10 - local * 170;
      final a = 0.14 * sin(pi * local);
      final r = 12 + local * 28;
      final steam = Paint()
        ..color = Colors.white.withValues(alpha: a)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
      c.drawCircle(Offset(x, y), r, steam);
      c.drawCircle(Offset(x - r * 0.6, y + r * 0.4), r * 0.7, steam);
      c.drawCircle(Offset(x + r * 0.6, y + r * 0.3), r * 0.6, steam);
    }
  }
}

// ---------------------------------------------------------------------------
// 5. Lluvia de ingredientes
// ---------------------------------------------------------------------------

class _LluviaPainter extends _BackdropPainter {
  _LluviaPainter(super.clock, this.dpr);

  final double dpr;
  static final Map<(int, double), ui.Image> _cache = {};

  /// Cada ingrediente se dibuja una sola vez como imagen.
  static ui.Image _food(int value, double dpr) =>
      _cache.putIfAbsent((value, dpr), () {
        final rec = ui.PictureRecorder();
        final c = Canvas(rec)..scale(dpr);
        foodPainter(value).paint(c, const Size(64, 64));
        final px = (64 * dpr).round();
        return rec.endRecording().toImageSync(px, px);
      });

  static const _normal = 18;
  static const _wonExtra = 26;

  @override
  void paint(Canvas c, Size size) {
    final t = clock.t;
    final rect = Offset.zero & size;
    c.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2F6B3A), Color(0xFF24552D)],
        ).createShader(rect),
    );

    final won = clock.mood == BackdropMood.won;
    final lost = clock.mood == BackdropMood.lost;
    final count = won ? _normal + _wonExtra : _normal;
    final alpha = won ? 0.8 : (lost ? 0.45 : 0.32);
    final span = size.height + 80;
    final since = t - clock.moodAt;

    for (var i = 0; i < count; i++) {
      final kind = lost ? 0 : (_hash(i, 1) * 4).floor();
      final s = 22 + 14 * _hash(i, 2);
      final speed = (14 + 16 * _hash(i, 3)) * (won ? 1.6 : 1);
      final x = size.width * _hash(i, 4) + sin(t * 0.6 + i) * 14;
      double y;
      if (i >= _normal) {
        // Los extras de la victoria entran desde arriba.
        y = -40 - _hash(i, 5) * span * 0.6 + since * speed * 2.2;
        if (y > size.height + 40) y = ((y + 40) % span) - 40;
      } else {
        y = ((t * speed + _hash(i, 5) * span) % span) - 40;
      }
      final dir = _hash(i, 7) > 0.5 ? 1 : -1;
      final rot = t * (0.3 + 0.6 * _hash(i, 6)) * dir + _hash(i, 8) * 6;

      final img = _food(kind, dpr);
      c.save();
      c.translate(x, y);
      c.rotate(rot);
      c.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        Rect.fromCenter(center: Offset.zero, width: s, height: s),
        Paint()
          ..color = Colors.white.withValues(alpha: alpha)
          ..filterQuality = FilterQuality.medium,
      );
      c.restore();
    }
  }
}
