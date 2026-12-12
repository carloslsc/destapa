import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../game_logic.dart';
import '../palette.dart';
import 'food_painters.dart';
import 'lid_burst.dart';

/// Una olla del tablero que gira al destaparse.
class FlipTile extends StatefulWidget {
  const FlipTile({
    super.key,
    required this.value,
    required this.open,
    required this.late,
    required this.won,
    required this.hit,
    required this.delay,
    required this.marks,
    required this.semanticLabel,
    required this.onTap,
    required this.onLongPress,
    this.look = Offset.zero,
  });

  /// Hacia dónde mira el personaje de la olla destapada (dirección en
  /// pantalla, largo 0 a 1; 0 = al frente).
  final Offset look;

  /// 0 = chile, 1 frijol, 2 elote o 3 aguacate.
  final int value;
  final bool open;

  /// Se destapó al terminar la ronda (no la volteó el jugador).
  final bool late;
  final bool won;

  /// Es el chile que tocó el jugador.
  final bool hit;
  final Duration delay;
  final Set<Mark> marks;
  final String semanticLabel;
  final VoidCallback onTap;

  /// Recibe el rectángulo de la casilla en pantalla, para abrir el menú
  /// de notas a su alrededor.
  final ValueChanged<Rect> onLongPress;

  @override
  State<FlipTile> createState() => _FlipTileState();
}

class _FlipTileState extends State<FlipTile> with TickerProviderStateMixin {
  late final AnimationController _flip = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 380));
  late final AnimationController _fx = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 450));

  /// Tapa que sale volando al destapar un ingrediente.
  late final AnimationController _lid = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1000));
  OverlayEntry? _lidEntry;
  bool _lidMode = false;
  Timer? _flipTimer;
  Timer? _fxTimer;

  /// Vida del personaje destapado: parpadea de vez en cuando y, a ratos,
  /// saluda con la mano o se echa un bailecito.
  late final AnimationController _blink = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 180));
  late final AnimationController _act = AnimationController(vsync: this);
  bool _dancing = false;
  Timer? _blinkTimer;
  Timer? _actTimer;
  final _rng = Random();

  @override
  void initState() {
    super.initState();
    if (widget.open) _flip.value = 1;
    if (widget.open && !widget.late) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _startIdle());
    }
  }

  @override
  void didUpdateWidget(covariant FlipTile old) {
    super.didUpdateWidget(old);
    if (widget.open && !old.open) {
      _start();
      // Empieza a moverse cuando ya cayó la tapa.
      if (!widget.late) _startIdle();
    }
    if (!widget.open && old.open) _stopIdle();
  }

  void _startIdle() {
    if (!mounted || !widget.open || widget.late) return;
    _scheduleBlink();
    _scheduleAct(first: true);
  }

  void _stopIdle() {
    _blinkTimer?.cancel();
    _actTimer?.cancel();
    _blink.reset();
    _act.reset();
  }

  bool get _reduced => MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  void _scheduleBlink() {
    _blinkTimer?.cancel();
    _blinkTimer =
        Timer(Duration(milliseconds: 2200 + _rng.nextInt(4000)), () async {
      if (!mounted || !widget.open) return;
      if (!_reduced) {
        await _blink.forward(from: 0).orCancel.catchError((_) {});
        // A veces parpadea dos veces seguidas.
        if (mounted && _rng.nextDouble() < 0.25) {
          await _blink.forward(from: 0).orCancel.catchError((_) {});
        }
        if (mounted) _blink.value = 0;
      }
      if (mounted) _scheduleBlink();
    });
  }

  void _scheduleAct({bool first = false}) {
    _actTimer?.cancel();
    final wait = first ? 1500 + _rng.nextInt(5000) : 6000 + _rng.nextInt(9000);
    _actTimer = Timer(Duration(milliseconds: wait), () async {
      if (!mounted || !widget.open) return;
      if (!_reduced) {
        _dancing = _rng.nextBool();
        _act.duration = Duration(milliseconds: _dancing ? 2000 : 1500);
        await _act.forward(from: 0).orCancel.catchError((_) {});
        if (mounted) _act.value = 0;
      }
      if (mounted) _scheduleAct();
    });
  }

  void _start() {
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduce) {
      _flip.value = 1;
      return;
    }
    final bombFx = widget.hit || (widget.late && widget.value == 0);
    if (bombFx) {
      final extra = Duration(milliseconds: widget.hit ? 100 : 250);
      _fxTimer = Timer(widget.delay + extra, () {
        if (mounted) _fx.forward(from: 0);
      });
    }

    // Olla destapada por el jugador (ingrediente o chile): la tapa sale
    // volando. _start corre dentro de didUpdateWidget (en plena construcción)
    // y el Overlay no se puede modificar ahí; por eso se lanza al terminar el
    // cuadro. Si no se puede lanzar, la olla usa el giro normal.
    // Las ollas que se revelan solas al terminar la ronda siguen girando.
    if (!widget.late) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (!_launchLid()) _flip.forward();
      });
      return;
    }

    _flipTimer = Timer(widget.delay, () {
      if (mounted) _flip.forward();
    });
  }

  /// Lanza la tapa por el Overlay. Devuelve false si no se pudo (y entonces
  /// la olla usa el giro normal).
  bool _launchLid() {
    final overlay = Overlay.maybeOf(context);
    final box = context.findRenderObject() as RenderBox?;
    final overlayBox = overlay?.context.findRenderObject() as RenderBox?;
    if (overlay == null || box == null || !box.hasSize || overlayBox == null) {
      return false;
    }
    // Se calculan una sola vez: el Overlay puede reconstruir la entrada a
    // medio vuelo y la tapa no debe cambiar de lado ni de punto de partida.
    final size = box.size;
    final origin = box.localToGlobal(Offset.zero, ancestor: overlayBox);
    final dir = Random().nextBool() ? 1.0 : -1.0;
    final color = widget.value == 0 ? Pal.bomb : Pal.number(widget.value);
    _lidEntry = OverlayEntry(
      builder: (_) => LidBurst(
        animation: _lid,
        origin: origin,
        size: size,
        dir: dir,
        color: color,
      ),
    );
    overlay.insert(_lidEntry!);
    _lidMode = true;
    _flip.value = 1;
    _lid.forward(from: 0).whenCompleteOrCancel(_removeLid);
    return true;
  }

  void _removeLid() {
    _lidEntry?.remove();
    _lidEntry = null;
  }

  @override
  void dispose() {
    _flipTimer?.cancel();
    _fxTimer?.cancel();
    _blinkTimer?.cancel();
    _actTimer?.cancel();
    _blink.dispose();
    _act.dispose();
    _removeLid();
    _flip.dispose();
    _fx.dispose();
    _lid.dispose();
    super.dispose();
  }

  void _longPress() {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    widget.onLongPress(box.localToGlobal(Offset.zero) & box.size);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      excludeSemantics: true,
      onTap: widget.onTap,
      onLongPress: widget.open ? null : _longPress,
      onLongPressHint: 'poner notas',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onLongPress: _longPress,
        child: AnimatedBuilder(
          animation: Listenable.merge([_flip, _fx, _lid]),
          builder: (context, _) {
            final t = Curves.easeOutBack.transform(_flip.value);
            final angle = t * pi;
            final showFace = angle > pi / 2;

            var dx = 0.0;
            var scale = 1.0;
            final f = _fx.value;
            if (f > 0 && f < 1) {
              if (widget.hit) {
                dx = sin(f * pi * 6) * 4 * (1 - f);
              } else {
                scale = f < 0.7
                    ? 0.6 + (1.12 - 0.6) * (f / 0.7)
                    : 1.12 - 0.12 * ((f - 0.7) / 0.3);
              }
            }

            // El ingrediente brota de la olla mientras la tapa sale volando.
            final l = _lid.value;
            if (_lidMode && l < 1) {
              final p = ((l - 0.04) / 0.36).clamp(0.0, 1.0);
              scale *= 0.55 + 0.45 * Curves.easeOutBack.transform(p);
            }

            final side = showFace
                ? Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.rotationY(pi),
                    child: _face(),
                  )
                : _back();

            return Transform.translate(
              offset: Offset(dx, 0),
              child: Transform.scale(
                scale: scale,
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.0015)
                    ..rotateY(angle),
                  child: side,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _back() {
    return LayoutBuilder(builder: (context, cons) {
      final s = cons.maxWidth;
      final m = widget.marks;
      return Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: LidPainter())),
          // Las notas se muestran como ingredientes al centro de la tapa:
          // una grande, dos lado a lado, o tres o cuatro en un grupo de 2 x 2.
          if (m.isNotEmpty) Center(child: _notes(m, s)),
        ],
      );
    });
  }

  Widget _notes(Set<Mark> m, double s) {
    final list = [
      for (final mk in Mark.values)
        if (m.contains(mk)) mk
    ];
    final size = switch (list.length) {
      1 => s * 0.46,
      2 => s * 0.36,
      _ => s * 0.31,
    };
    final gap = s * 0.02;
    Widget row(List<Mark> marks) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final mk in marks)
              Padding(
                padding: EdgeInsets.all(gap / 2),
                child: _MarkChip(mark: mk, size: size),
              ),
          ],
        );
    if (list.length <= 2) return row(list);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [row(list.sublist(0, 2)), row(list.sublist(2))],
    );
  }

  /// Parpadeo (sube y baja) y saludo o baile en curso.
  Motion get _motion {
    final b = _blink.value;
    final a = _act.value;
    return Motion(
      blink: b == 0 ? 0 : 1 - (2 * b - 1).abs(),
      wave: _dancing ? 0 : a,
      dance: _dancing ? a : 0,
    );
  }

  Widget _face() {
    final v = widget.value;
    final isBomb = v == 0;
    final red = isBomb && (widget.hit || widget.late);
    final fill = isBomb ? (red ? Pal.bomb : Pal.bombFace) : Pal.face;
    final opacity = widget.late && !isBomb ? (widget.won ? 0.6 : 0.45) : 1.0;

    return Opacity(
      opacity: opacity,
      child: LayoutBuilder(builder: (context, cons) {
        final s = cons.maxWidth;
        return Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: PotInsidePainter(
                  fill: fill,
                  ring: isBomb && widget.late ? Colors.white : null,
                ),
              ),
            ),
            Center(
              child: SizedBox(
                // Los personajes (con accesorios) llenan más la olla.
                width: s * 0.66,
                height: s * 0.66,
                // Las pupilas se mueven suave hacia la olla que se tocó.
                child: TweenAnimationBuilder<Offset>(
                  tween: Tween(end: widget.look),
                  duration: Duration(
                      milliseconds:
                          (MediaQuery.maybeOf(context)?.disableAnimations ??
                                  false)
                              ? 0
                              : 260),
                  curve: Curves.easeOutCubic,
                  builder: (context, look, _) => AnimatedBuilder(
                    animation: Listenable.merge([_blink, _act]),
                    builder: (context, _) => CustomPaint(
                      painter: foodPainter(v,
                          chileOutline: red ? Colors.white : null,
                          face: true,
                          look: look,
                          motion: _motion),
                    ),
                  ),
                ),
              ),
            ),
            // Valor del ingrediente, para poder sumar.
            if (!isBomb)
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: s * 0.32,
                  height: s * 0.32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Pal.number(v),
                    shape: BoxShape.circle,
                    border: Border.all(color: Pal.cream, width: 1.5),
                  ),
                  child: Text(
                    '$v',
                    style: GoogleFonts.bungee(
                      fontSize: s * 0.18,
                      height: 1,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }
}

/// Chip pequeño de una nota sobre la tapa.
class _MarkChip extends StatelessWidget {
  const _MarkChip({required this.mark, required this.size});

  final Mark mark;
  final double size;

  @override
  Widget build(BuildContext context) {
    final value = Mark.values.indexOf(mark); // 0 chile, 1-3 ingredientes
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Pal.cream,
        shape: BoxShape.circle,
        border: Border.all(
          color: value == 0 ? Pal.bomb : Pal.number(value),
          width: max(1.5, size * 0.08),
        ),
        boxShadow: const [
          BoxShadow(color: Color(0x40000000), offset: Offset(0, 1)),
        ],
      ),
      child: SizedBox(
        width: size * 0.74,
        height: size * 0.74,
        child: CustomPaint(painter: foodPainter(value)),
      ),
    );
  }
}
