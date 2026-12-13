import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../palette.dart';
import 'food_painters.dart';

/// Fondos que se pueden elegir para la pantalla de juego.
enum GameBackdrop {
  classic,
  papelPicado,
  talavera,
  picor,
  mercado,
  lluvia,
  mariachi,
  agave,
  cempasuchil,
}

extension GameBackdropInfo on GameBackdrop {
  String get title => switch (this) {
        GameBackdrop.classic => 'Clásico',
        GameBackdrop.papelPicado => 'Papel picado',
        GameBackdrop.talavera => 'Talavera',
        GameBackdrop.picor => 'El picor del nivel',
        GameBackdrop.mercado => 'Mercado de noche',
        GameBackdrop.lluvia => 'Lluvia de ingredientes',
        GameBackdrop.mariachi => 'Serenata de mariachi',
        GameBackdrop.agave => 'Atardecer de agave',
        GameBackdrop.cempasuchil => 'Flores de cempasúchil',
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
        GameBackdrop.mariachi =>
          'Mariachis bajo la luna; al ganar, llueven notas.',
        GameBackdrop.agave =>
          'Campo de agave azul al atardecer, con pájaros y luciérnagas.',
        GameBackdrop.cempasuchil =>
          'Arcos de flores, pétalos que caen y luz de veladoras.',
      };

  /// Si los paneles y textos deben ir en tono oscuro sobre este fondo.
  bool darkTone(int level) => switch (this) {
        GameBackdrop.classic => false,
        GameBackdrop.papelPicado => false,
        GameBackdrop.talavera => false,
        GameBackdrop.picor => level >= 4,
        GameBackdrop.mercado => true,
        GameBackdrop.lluvia => true,
        GameBackdrop.mariachi => true,
        GameBackdrop.agave => true,
        GameBackdrop.cempasuchil => true,
      };

  /// Fondo guardado; si no hay ninguno, el atardecer de agave.
  static GameBackdrop fromName(String? name) =>
      GameBackdrop.values.firstWhere((b) => b.name == name,
          orElse: () => GameBackdrop.agave);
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
    GameBackdrop.mariachi => _MariachiPainter(clock),
    GameBackdrop.agave => _AgavePainter(clock),
    GameBackdrop.cempasuchil => _CempasuchilPainter(clock, dpr),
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

// ---------------------------------------------------------------------------
// 6. Serenata de mariachi
// ---------------------------------------------------------------------------

class _MariachiPainter extends _BackdropPainter {
  _MariachiPainter(super.clock);

  static const _ink = Color(0xFF12071C);
  static const _wood = Color(0xFF4A2433);
  static const _gold = Color(0xFFF2C25B);
  static const _tie = Color(0xFFD62839);

  /// Instrumento de cada músico: 0 violín, 1 trompeta, 2 guitarrón,
  /// 3 vihuela.
  static const _band = [0, 1, 2, 1, 3, 0];

  /// Un vaivén por compás (son a unos 100 golpes por minuto).
  static const _bar = 1.2;

  @override
  void paint(Canvas c, Size size) {
    final t = clock.t;
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    final won = clock.mood == BackdropMood.won;
    final lost = clock.mood == BackdropMood.lost;

    c.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0D0722), Color(0xFF2A0E3E), Color(0xFF5C1733)],
          stops: [0, 0.62, 1],
        ).createShader(rect),
    );

    // Estrellas.
    for (var i = 0; i < 36; i++) {
      final a =
          0.15 + 0.25 * (0.5 + 0.5 * sin(t * (0.5 + _hash(i, 11)) + i * 2.1));
      c.drawCircle(
          Offset(w * _hash(i, 12), h * 0.6 * _hash(i, 13)),
          0.8 + 0.7 * _hash(i, 14),
          Paint()..color = Colors.white.withValues(alpha: a));
    }

    // Luna llena.
    final moon = Offset(w * 0.82, h * 0.12);
    c.drawCircle(
      moon,
      70,
      Paint()
        ..shader =
            const RadialGradient(colors: [Color(0x55FFF1C9), Color(0x00FFF1C9)])
                .createShader(Rect.fromCircle(center: moon, radius: 70)),
    );
    c.drawCircle(moon, 24, Paint()..color = const Color(0xFFFFF1C9));
    final crater = Paint()..color = const Color(0x249C7A4E);
    for (final (dx, dy, r) in [
      (-7.0, -5.0, 5.0),
      (6.0, 4.0, 4.0),
      (-2.0, 9.0, 3.0),
      (9.0, -8.0, 2.5),
    ]) {
      c.drawCircle(moon + Offset(dx, dy), r, crater);
    }

    // Luz cálida del escenario detrás de los músicos.
    final stage = Rect.fromCircle(
        center: Offset(w / 2, h + 30), radius: max(w, 260.0) * 0.75);
    c.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFFFF9A3C).withValues(alpha: lost ? 0.2 : 0.42),
          const Color(0x00FF9A3C),
        ]).createShader(stage),
    );

    // Piso de la plaza.
    final floorY = h - 14;
    c.drawRect(Rect.fromLTRB(0, floorY, w, h),
        Paint()..color = const Color(0xFF1C0A1F));

    // Músicos, que se mecen al ritmo (al ganar, brincan).
    final n = (w / 70).floor().clamp(4, _band.length);
    final gap = w / n;
    final feet = <Offset>[];
    for (var i = 0; i < n; i++) {
      final phase = t * 2 * pi / _bar + i * 0.9;
      final sway = (won ? 0.08 : 0.035) * sin(phase);
      final hop = (won ? 7.0 : 1.2) * sin(phase * 2).abs();
      final p = Offset(gap * (i + 0.5), floorY + 2 - hop);
      feet.add(p);
      c.save();
      c.translate(p.dx, p.dy);
      c.rotate(sway);
      _musician(c, _band[i % _band.length], t, i);
      c.restore();
    }

    // Notas que salen de los instrumentos y suben.
    final count = won ? 28 : (lost ? 6 : 12);
    final rise = h * 0.6;
    for (var i = 0; i < count; i++) {
      final speed = (22 + 18 * _hash(i, 21)) * (won ? 1.8 : (lost ? 0.5 : 1.0));
      final period = rise / speed;
      final local = ((t + _hash(i, 22) * period) % period) / period;
      final from = feet[i % feet.length];
      final x = from.dx + (_hash(i, 23) - 0.5) * 50 + sin(t * 1.4 + i) * 14;
      final y = from.dy - 95 - local * rise;
      final a = sin(pi * local) * (lost ? 0.35 : 0.85);
      final s = 4.5 + 2.5 * _hash(i, 24);
      final color = lost ? const Color(0xFF9C90B8) : const Color(0xFFFFD27A);
      c.save();
      c.translate(x, y);
      c.rotate(0.25 * sin(t * 2 + i));
      _note(c, s, color.withValues(alpha: a), _hash(i, 25) > 0.6);
      c.restore();
    }
  }

  /// Corchea (o dos unidas) con la cabeza en (0, 0).
  void _note(Canvas c, double s, Color color, bool pair) {
    final fill = Paint()..color = color;
    final stem = Paint()
      ..color = color
      ..strokeWidth = s * 0.28
      ..strokeCap = StrokeCap.round;
    void head(double dx) {
      c.save();
      c.translate(dx, 0);
      c.rotate(-0.4);
      c.drawOval(
          Rect.fromCenter(
              center: Offset.zero, width: s * 1.5, height: s * 1.05),
          fill);
      c.restore();
      c.drawLine(Offset(dx + s * 0.62, -s * 0.15),
          Offset(dx + s * 0.62, -s * 3), stem);
    }

    head(0);
    if (pair) {
      head(s * 2.2);
      c.drawRect(Rect.fromLTRB(s * 0.48, -s * 3.1, s * 2.96, -s * 2.45), fill);
    } else {
      c.drawPath(
        Path()
          ..moveTo(s * 0.62, -s * 3)
          ..quadraticBezierTo(s * 1.9, -s * 2.3, s * 1.5, -s * 1.1)
          ..quadraticBezierTo(s * 1.6, -s * 2.0, s * 0.62, -s * 2.2)
          ..close(),
        fill,
      );
    }
  }

  /// Silueta de un mariachi con traje de charro, parado en (0, 0).
  void _musician(Canvas c, int kind, double t, int i) {
    final ink = Paint()..color = _ink;
    final gold = Paint()..color = _gold.withValues(alpha: 0.85);
    final trim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = _gold.withValues(alpha: 0.7);
    final arm = Paint()
      ..color = _ink
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    // Botas y pantalón ajustado.
    for (final x in [-11.0, 2.0]) {
      c.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(x, -5, 9, 5), const Radius.circular(2)),
          ink);
    }
    c.drawPath(
        Path()
          ..moveTo(-9, -44)
          ..lineTo(-0.8, -44)
          ..lineTo(-2.5, -4)
          ..lineTo(-8.5, -4)
          ..close(),
        ink);
    c.drawPath(
        Path()
          ..moveTo(0.8, -44)
          ..lineTo(9, -44)
          ..lineTo(8.5, -4)
          ..lineTo(2.5, -4)
          ..close(),
        ink);
    // Botonadura de plata en las costuras.
    for (var k = 0; k < 7; k++) {
      final y = -40 + k * 5.5;
      final dx = 9.4 - k * 0.1;
      c.drawCircle(Offset(-dx, y), 0.9, gold);
      c.drawCircle(Offset(dx, y), 0.9, gold);
    }
    // Chaquetilla corta, cabeza y moño.
    c.drawPath(
        Path()
          ..moveTo(-10, -42)
          ..lineTo(10, -42)
          ..lineTo(12, -63)
          ..quadraticBezierTo(0, -68, -12, -63)
          ..close(),
        ink);
    c.drawCircle(const Offset(0, -71), 6.5, ink);
    final tie = Paint()..color = _tie;
    for (final d in [-5.0, 5.0]) {
      c.drawPath(
          Path()
            ..moveTo(0, -64)
            ..lineTo(d, -66.5)
            ..lineTo(d, -61.5)
            ..close(),
          tie);
    }
    // Sombrero de ala ancha con galón dorado.
    final brim =
        Rect.fromCenter(center: const Offset(0, -76), width: 48, height: 9);
    c.drawOval(brim, ink);
    c.drawPath(
        Path()
          ..moveTo(-8.5, -77)
          ..cubicTo(-9, -88, -4, -95, 0, -95)
          ..cubicTo(4, -95, 9, -88, 8.5, -77)
          ..close(),
        ink);
    c.drawArc(brim, 0.1, pi - 0.2, false, trim);
    c.drawLine(
        const Offset(-8.6, -80),
        const Offset(8.6, -80),
        Paint()
          ..color = _gold.withValues(alpha: 0.7)
          ..strokeWidth = 1.4);

    final beat = t * 2 * pi / (_bar / 2) + i;
    final wood = Paint()..color = _wood;
    switch (kind) {
      case 0: // Violín bajo la barbilla y el arco que va y viene.
        c.drawLine(const Offset(-11, -60), const Offset(-23, -57), arm);
        c.save();
        c.translate(-9, -63);
        c.rotate(-0.35);
        final body = Rect.fromCenter(center: Offset.zero, width: 15, height: 9);
        c.drawLine(
            const Offset(-6, 0),
            const Offset(-18, 0),
            Paint()
              ..color = _wood
              ..strokeWidth = 2.2);
        c.drawOval(body, wood);
        c.drawOval(body, trim);
        c.restore();
        const dir = Offset(-0.919, -0.394);
        final hand = const Offset(12, -54) + dir * (5 * sin(beat));
        c.drawPath(
            Path()
              ..moveTo(11, -61)
              ..lineTo(16, -52)
              ..lineTo(hand.dx, hand.dy),
            arm);
        c.drawLine(
            hand,
            hand + dir * 34,
            Paint()
              ..color = _gold.withValues(alpha: 0.8)
              ..strokeWidth = 1);
      case 1: // Trompeta dorada hacia arriba.
        c.drawLine(const Offset(-10, -60), const Offset(5, -68), arm);
        c.drawLine(const Offset(10, -60), const Offset(10, -69), arm);
        c.save();
        c.translate(4, -71);
        c.rotate(-0.25 + 0.06 * sin(beat));
        c.drawRect(const Rect.fromLTWH(0, -1.2, 20, 2.4), gold);
        for (final x in [6.0, 8.5, 11.0]) {
          c.drawRect(Rect.fromLTWH(x, -5, 1.6, 4), gold);
        }
        c.drawPath(
            Path()
              ..moveTo(18, -1.5)
              ..lineTo(26, -5.5)
              ..lineTo(26, 5.5)
              ..lineTo(18, 1.5)
              ..close(),
            gold);
        c.drawCircle(
            const Offset(25, -3),
            1.2,
            Paint()
              ..color = Colors.white
                  .withValues(alpha: 0.4 + 0.4 * (0.5 + 0.5 * sin(beat))));
        c.restore();
      default: // Guitarrón (grande) o vihuela (chica), rasgueados.
        final big = kind == 2;
        c.save();
        c.translate(big ? 1 : 2, big ? -50 : -54);
        c.rotate(big ? -0.5 : -0.55);
        final neck = big ? 30.0 : 24.0;
        c.drawRect(Rect.fromLTWH(-2, -neck - 4, 4, neck), wood);
        c.drawRect(Rect.fromLTWH(-3, -neck - 8, 6, 6), wood);
        if (big) {
          final body = RRect.fromRectAndRadius(
              Rect.fromCenter(
                  center: const Offset(0, 2), width: 30, height: 30),
              const Radius.circular(12));
          c.drawRRect(body, wood);
          c.drawRRect(body, trim);
          c.drawCircle(const Offset(0, -3), 4, ink);
        } else {
          final shape = Path()
            ..addOval(Rect.fromCircle(center: const Offset(0, -4), radius: 7))
            ..addOval(Rect.fromCircle(center: const Offset(0, 4), radius: 8.5));
          c.drawPath(shape, wood);
          c.drawCircle(const Offset(0, -1), 2.6, ink);
        }
        c.drawLine(
            Offset(-5, big ? 10 : 8),
            Offset(5, big ? 10 : 8),
            Paint()
              ..color = _gold.withValues(alpha: 0.7)
              ..strokeWidth = 1.2);
        c.restore();
        c.drawLine(const Offset(-11, -60), Offset(-12, big ? -70 : -68), arm);
        final strum = Offset(6 + 2.5 * sin(beat * 2), big ? -46 : -50);
        c.drawPath(
            Path()
              ..moveTo(11, -60)
              ..lineTo(13, -52)
              ..lineTo(strum.dx, strum.dy),
            arm);
    }
  }
}

// ---------------------------------------------------------------------------
// 7. Atardecer de agave
// ---------------------------------------------------------------------------

class _AgavePainter extends _BackdropPainter {
  _AgavePainter(super.clock);

  /// El campo (cerros y agaves) no se mueve: se graba una vez por tamaño.
  static final Map<Size, ui.Picture> _fields = {};

  static double _horizon(Size s) => s.height * 0.76;

  static ui.Picture _field(Size size) {
    if (_fields.length > 6) _fields.clear();
    return _fields.putIfAbsent(size, () {
      final rec = ui.PictureRecorder();
      _paintField(Canvas(rec), size);
      return rec.endRecording();
    });
  }

  static void _paintField(Canvas c, Size size) {
    final w = size.width, h = size.height, hz = _horizon(size);
    // Cerros lejanos y cercanos (líneas suaves).
    for (final (color, base, amp, seed) in [
      (const Color(0xFF9A4A78), hz + 2, 46.0, 3.0),
      (const Color(0xFF5E2660), hz + 6, 24.0, 7.0),
    ]) {
      const steps = 12;
      final pts = [
        for (var k = 0; k <= steps; k++)
          Offset(
            w * k / steps,
            base -
                amp *
                    (0.3 +
                        0.7 *
                            (0.5 +
                                0.5 *
                                    sin(k * 1.3 + seed) *
                                    cos(k * 0.45 + seed * 0.5))),
          ),
      ];
      final p = Path()
        ..moveTo(0, h)
        ..lineTo(pts.first.dx, pts.first.dy);
      for (var k = 1; k < pts.length; k++) {
        final mid = (pts[k - 1] + pts[k]) / 2;
        p.quadraticBezierTo(pts[k - 1].dx, pts[k - 1].dy, mid.dx, mid.dy);
      }
      p
        ..lineTo(pts.last.dx, pts.last.dy)
        ..lineTo(w, h)
        ..close();
      c.drawPath(p, Paint()..color = color);
    }

    final ground = Rect.fromLTRB(0, hz + 4, w, h);
    c.drawRect(
      ground,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3B2050), Color(0xFF1B1230)],
        ).createShader(ground),
    );

    // Hileras de agave, más grandes y oscuras mientras más cerca.
    const rows = 6;
    for (var r = 0; r < rows; r++) {
      final k = (r + 1) / rows;
      final depth = pow(k, 1.7).toDouble();
      final y = hz + 8 + (h - hz - 4) * depth;
      final s = 7 + 36 * depth;
      final spacing = s * 1.9;
      final color =
          Color.lerp(const Color(0xFF5A6283), const Color(0xFF123640), k)!;
      final light =
          Color.lerp(const Color(0xFF8088A6), const Color(0xFF5A9C94), k)!;
      final offset = (r.isOdd ? spacing / 2 : 0) + _hash(r, 41) * spacing * 0.3;
      var j = 0;
      for (var x = -spacing + offset; x < w + spacing; x += spacing, j++) {
        _agave(c, Offset(x + (_hash(j, r + 50) - 0.5) * s * 0.4, y), s, color,
            light);
      }
    }
  }

  static void _agave(
      Canvas c, Offset base, double s, Color color, Color light) {
    final fill = Paint()..color = color;
    final rib = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(0.6, s * 0.025)
      ..color = light.withValues(alpha: 0.75);
    // De las hojas de afuera a las de en medio.
    for (final a in [-1.25, 1.25, -0.95, 0.95, -0.62, 0.62, -0.3, 0.3, 0.0]) {
      final len = s * (0.62 + 0.38 * cos(a));
      final wid = s * 0.11;
      final dir = Offset(sin(a), -cos(a));
      final nrm = Offset(cos(a), sin(a));
      final tip = base + dir * len;
      final ctrl = base + dir * (len * 0.55) + nrm * (a.sign * len * 0.06);
      final l = nrm * wid;
      c.drawPath(
        Path()
          ..moveTo(base.dx - l.dx, base.dy - l.dy)
          ..quadraticBezierTo(
              ctrl.dx - l.dx * 0.8, ctrl.dy - l.dy * 0.8, tip.dx, tip.dy)
          ..quadraticBezierTo(ctrl.dx + l.dx * 0.8, ctrl.dy + l.dy * 0.8,
              base.dx + l.dx, base.dy + l.dy)
          ..close(),
        fill,
      );
      c.drawPath(
        Path()
          ..moveTo(base.dx, base.dy)
          ..quadraticBezierTo(ctrl.dx, ctrl.dy, tip.dx, tip.dy),
        rib,
      );
    }
  }

  @override
  void paint(Canvas c, Size size) {
    final t = clock.t;
    final w = size.width, h = size.height;
    final hz = _horizon(size);
    final won = clock.mood == BackdropMood.won;

    final sky = Rect.fromLTRB(0, 0, w, hz + 10);
    c.drawRect(
      sky,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF241341),
            Color(0xFF5E2361),
            Color(0xFFB43E68),
            Color(0xFFEE7B4A),
            Color(0xFFFFC16A),
          ],
          stops: [0, 0.3, 0.55, 0.8, 1],
        ).createShader(sky),
    );

    // Sol que se pone detrás de los cerros; al ganar, brilla más.
    final r = (min(w, h) * 0.13).clamp(30.0, 64.0);
    final sun = Offset(w * 0.5, hz - r * 0.35 + 3 * sin(t * 0.25));
    final pulse =
        won ? 1 + 0.3 * (0.5 + 0.5 * sin((t - clock.moodAt) * 4)) : 1.0;
    c.drawCircle(
      sun,
      r * 3.2 * pulse,
      Paint()
        ..shader = const RadialGradient(colors: [
          Color(0x88FFD27A),
          Color(0x00FFD27A)
        ]).createShader(Rect.fromCircle(center: sun, radius: r * 3.2 * pulse)),
    );
    c.drawCircle(
      sun,
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFF3C4), Color(0xFFFFB04A)],
        ).createShader(Rect.fromCircle(center: sun, radius: r)),
    );

    // Nubes alargadas que pasan despacio.
    for (var i = 0; i < 6; i++) {
      final len = 90 + 140 * _hash(i, 51);
      final th = 6 + 8 * _hash(i, 52);
      final y = hz * (0.12 + 0.62 * _hash(i, 53));
      final speed = 3 + 6 * _hash(i, 54);
      final x = ((t * speed + _hash(i, 55) * (w + len)) % (w + len)) - len;
      final cloud = Paint()
        ..color = Color.lerp(
                const Color(0xFF9C5A9E), const Color(0xFFFFB7A0), y / hz)!
            .withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
      c.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(x, y, len, th), Radius.circular(th / 2)),
          cloud);
      c.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(x + len * 0.25, y - th * 0.6, len * 0.5, th * 0.8),
              Radius.circular(th / 2)),
          cloud);
    }

    c.drawPicture(_field(size));

    // Pájaros a lo lejos.
    final bird = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xCC2A1130);
    for (var i = 0; i < 4; i++) {
      final speed = 16 + 10 * _hash(i, 61);
      final x = ((t * speed + _hash(i, 62) * (w + 60)) % (w + 60)) - 30;
      final y = hz * (0.25 + 0.35 * _hash(i, 63)) + sin(t * 0.8 + i) * 6;
      final flap = sin(t * 7 + i * 2);
      final wing = 5 + 2 * _hash(i, 64);
      c.drawPath(
        Path()
          ..moveTo(x - wing, y - flap * wing * 0.5)
          ..quadraticBezierTo(x - wing * 0.4, y - wing * 0.3, x, y)
          ..quadraticBezierTo(
              x + wing * 0.4, y - wing * 0.3, x + wing, y - flap * wing * 0.5),
        bird,
      );
    }

    // Luciérnagas sobre el campo.
    for (var i = 0; i < 14; i++) {
      final x = w * _hash(i, 71) + sin(t * 0.5 + i) * 20;
      final y = hz +
          (h - hz) * (0.1 + 0.7 * _hash(i, 72)) +
          cos(t * 0.7 + i * 1.3) * 10;
      final blink = 0.5 + 0.5 * sin(t * (1.5 + _hash(i, 73)) + i * 3);
      final a = pow(blink, 3).toDouble() * (won ? 1 : 0.7);
      c.drawCircle(
          Offset(x, y),
          5,
          Paint()
            ..color = const Color(0xFFFFE27A).withValues(alpha: a * 0.5)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
      c.drawCircle(Offset(x, y), 1.3,
          Paint()..color = const Color(0xFFFFF6C8).withValues(alpha: a));
    }

    // Al tocar un chile, el cielo se oscurece un momento.
    if (clock.mood == BackdropMood.lost && clock.animating) {
      final dt = t - clock.moodAt;
      if (dt < 0.9) {
        c.drawRect(
            Offset.zero & size,
            Paint()
              ..color = const Color(0xFF7A0A2A)
                  .withValues(alpha: 0.4 * (1 - dt / 0.9)));
      }
    }
  }
}

// ---------------------------------------------------------------------------
// 8. Flores de cempasúchil
// ---------------------------------------------------------------------------

class _CempasuchilPainter extends _BackdropPainter {
  _CempasuchilPainter(super.clock, this.dpr);

  final double dpr;
  static final Map<(int, double), ui.Image> _cache = {};

  /// Tonos de flor: pétalos de afuera, de en medio y del centro.
  static const _shades = [
    [Color(0xFFE2620A), Color(0xFFF7841C), Color(0xFFFFA62E)],
    [Color(0xFFEE8A0C), Color(0xFFFFA91F), Color(0xFFFFC94A)],
    [Color(0xFFC94A0A), Color(0xFFE86A14), Color(0xFFFF8E2A)],
  ];

  /// Cada flor se dibuja una sola vez como imagen.
  static ui.Image _flower(int shade, double dpr) =>
      _cache.putIfAbsent((shade, dpr), () {
        final rec = ui.PictureRecorder();
        final c = Canvas(rec)..scale(dpr);
        _paintFlower(c, 64, _shades[shade]);
        final px = (64 * dpr).round();
        return rec.endRecording().toImageSync(px, px);
      });

  static void _paintFlower(Canvas c, double s, List<Color> col) {
    final ctr = Offset(s / 2, s / 2);
    c.drawCircle(
        ctr + Offset(0, s * 0.03),
        s * 0.45,
        Paint()
          ..color = const Color(0x55000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
    // Tres coronas de pétalos rizados, de afuera hacia adentro.
    final rings = [
      (s * 0.30, 16, s * 0.13, col[0]),
      (s * 0.21, 13, s * 0.12, col[1]),
      (s * 0.12, 9, s * 0.10, col[2]),
    ];
    for (var r = 0; r < rings.length; r++) {
      final (rad, n, pr, color) = rings[r];
      final edge = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.014
        ..color = Color.lerp(color, Colors.black, 0.3)!.withValues(alpha: 0.55);
      for (var k = 0; k < n; k++) {
        final a = k * 2 * pi / n + r * 0.4;
        final p = ctr + Offset(cos(a), sin(a)) * rad;
        c.drawCircle(p, pr, Paint()..color = color);
        c.drawArc(
            Rect.fromCircle(center: p, radius: pr), a - 0.9, 1.8, false, edge);
      }
    }
    c.drawCircle(
        ctr, s * 0.07, Paint()..color = Color.lerp(col[2], col[0], 0.6)!);
    for (var k = 0; k < 6; k++) {
      final a = k * pi / 3;
      c.drawCircle(ctr + Offset(cos(a), sin(a)) * (s * 0.035), s * 0.012,
          Paint()..color = const Color(0xAA8A3A00));
    }
  }

  void _drawFlower(
      Canvas c, Offset p, double size, int shade, double rot, double alpha) {
    final img = _flower(shade, dpr);
    c.save();
    c.translate(p.dx, p.dy);
    c.rotate(rot);
    c.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      Rect.fromCenter(center: Offset.zero, width: size, height: size),
      Paint()
        ..color = Colors.white.withValues(alpha: alpha)
        ..filterQuality = FilterQuality.medium,
    );
    c.restore();
  }

  static const _petals = 22;
  static const _wonExtra = 34;

  @override
  void paint(Canvas c, Size size) {
    final t = clock.t;
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    final won = clock.mood == BackdropMood.won;
    final lost = clock.mood == BackdropMood.lost;

    c.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF341040), Color(0xFF56164F), Color(0xFF2A0B33)],
          stops: [0, 0.5, 1],
        ).createShader(rect),
    );

    // Luz de veladoras desde abajo.
    final glow =
        Rect.fromCircle(center: Offset(w / 2, h + 40), radius: max(w, h) * 0.6);
    c.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFFFF9A2E).withValues(alpha: lost ? 0.16 : 0.35),
          const Color(0x00FF9A2E),
        ]).createShader(glow),
    );

    // Destellos de las veladoras que suben despacio.
    for (var i = 0; i < 16; i++) {
      final r = 6 + 12 * _hash(i, 81);
      final speed = 6 + 10 * _hash(i, 82);
      final span = h + 60;
      final y = h + 30 - ((t * speed + _hash(i, 83) * span) % span);
      final x = w * _hash(i, 84) + sin(t * 0.4 + i) * 10;
      final flicker = 0.75 + 0.25 * sin(t * (5 + 3 * _hash(i, 85)) + i);
      final a = (0.08 + 0.1 * _hash(i, 86)) * flicker * (lost ? 0.5 : 1);
      c.drawCircle(
          Offset(x, y),
          r,
          Paint()
            ..color = const Color(0xFFFFB347).withValues(alpha: a)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.6));
    }

    // Pétalos que caen dando vueltas; al ganar, una lluvia de pétalos.
    final count = won ? _petals + _wonExtra : _petals;
    final span = h + 40;
    final since = t - clock.moodAt;
    for (var i = 0; i < count; i++) {
      final speed =
          (20 + 18 * _hash(i, 91)) * (won ? 1.5 : 1) * (lost ? 1.3 : 1);
      final x = w * _hash(i, 92) + sin(t * 1.2 + i) * 18;
      double y;
      if (i >= _petals) {
        y = -20 - _hash(i, 93) * span * 0.6 + since * speed * 2.2;
        if (y > h + 20) y = ((y + 20) % span) - 20;
      } else {
        y = ((t * speed + _hash(i, 93) * span) % span) - 20;
      }
      final dir = _hash(i, 94) > 0.5 ? 1 : -1;
      final rot = t * (1 + 2 * _hash(i, 95)) * dir + _hash(i, 96) * 6;
      final flip = max(0.25, cos(t * 3 + i).abs());
      var color = _shades[i % 3][1];
      if (lost) color = Color.lerp(color, const Color(0xFF6A4A5A), 0.5)!;
      c.save();
      c.translate(x, y);
      c.rotate(rot);
      c.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 7 * flip, height: 4.5),
          Paint()..color = color.withValues(alpha: 0.85));
      c.restore();
    }

    final alpha = lost ? 0.75 : 1.0;
    final swing = won ? 3.0 : 1.0;

    // Columnas de flores a los lados, a medio salir de la pantalla.
    var k = 0;
    for (final x in [-2.0, w + 2]) {
      for (var y = 70.0; y < h + 12; y += 24, k++) {
        _drawFlower(c, Offset(x + sin(t * 0.9 + k * 0.7) * swing, y), 24, k % 3,
            _hash(k, 97) * 6, alpha);
      }
    }

    // Dos arcos de flores arriba, como en un altar.
    for (final (y0, sag, seed) in [(-4.0, 8.0, 0), (18.0, 30.0, 1)]) {
      final n = (w / 22).ceil();
      for (var j = 0; j < n; j++) {
        final s = (j + 0.5) / n;
        final x = -10 + s * (w + 20);
        final y = y0 +
            4 * sag * s * (1 - s) +
            sin(t * 1.1 + j * 0.5 + seed) * 1.5 * swing;
        if (j.isOdd) {
          // Hojitas entre flor y flor.
          c.save();
          c.translate(x, y + 9);
          c.rotate(_hash(j, 98 + seed) - 0.5);
          c.drawOval(
              const Rect.fromLTWH(-6, -2.5, 12, 5),
              Paint()
                ..color = const Color(0xFF2F6B2A).withValues(alpha: alpha));
          c.restore();
        }
        _drawFlower(c, Offset(x, y), 22 + 4 * _hash(j, 99 + seed),
            (j + seed) % 3, _hash(j, 90 + seed) * 6, alpha);
      }
    }
  }
}
