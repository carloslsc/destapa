import 'dart:math';

import 'package:flutter/material.dart';

import '../game_logic.dart';
import '../palette.dart';
import 'food_painters.dart';

/// Abre el menú circular de notas alrededor de [anchor] (coordenadas globales
/// de la casilla). Cada botón (chile, frijol, elote o aguacate) pone o quita
/// esa nota y cierra el menú; tocar fuera también lo cierra.
Future<void> showRadialMarks({
  required BuildContext context,
  required Rect anchor,
  required Set<Mark> Function() current,
  required void Function(Mark) onToggle,
}) {
  final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Cerrar notas',
    barrierColor: const Color(0x59000000),
    transitionDuration: Duration(milliseconds: reduce ? 0 : 170),
    pageBuilder: (ctx, _, __) =>
        _RadialMarks(anchor: anchor, current: current, onToggle: onToggle),
    transitionBuilder: (ctx, anim, _, child) {
      final size = MediaQuery.sizeOf(ctx);
      final c = anchor.center;
      final align = Alignment(
        size.width == 0 ? 0 : c.dx / size.width * 2 - 1,
        size.height == 0 ? 0 : c.dy / size.height * 2 - 1,
      );
      return FadeTransition(
        opacity: anim,
        child: ScaleTransition(
          alignment: align,
          scale: Tween(begin: 0.55, end: 1.0)
              .chain(CurveTween(curve: Curves.easeOutBack))
              .animate(anim),
          child: child,
        ),
      );
    },
  );
}

/// Centros de los cuatro botones (chile, frijol, elote, aguacate, en el
/// sentido del reloj) alrededor de la olla en [center]. El menú siempre queda
/// centrado en la olla: si no cabe el círculo completo dentro de [bounds],
/// los botones se abren en medio círculo hacia el lado libre (o en un cuarto
/// de círculo, más amplio, en una esquina).
List<Offset> radialMarkPositions({
  required Offset center,
  required double tile,
  required double button,
  required Rect bounds,
}) {
  var r = max(tile / 2 + button / 2 + 8, 58.0);
  final reach = r + button / 2;
  final left = center.dx - reach < bounds.left;
  final right = center.dx + reach > bounds.right;
  final top = center.dy - reach < bounds.top;
  final bottom = center.dy + reach > bounds.bottom;

  List<double> angles;
  if (!left && !right && !top && !bottom) {
    // Círculo completo: chile arriba y luego 1, 2 y 3.
    angles = [-pi / 2, 0, pi / 2, pi];
  } else {
    // Hacia dónde hay espacio.
    final dx = (left ? 1.0 : 0.0) - (right ? 1.0 : 0.0);
    final dy = (top ? 1.0 : 0.0) - (bottom ? 1.0 : 0.0);
    final open = atan2(dy, dx);
    final corner = dx != 0 && dy != 0;
    // Medio círculo (60° entre botones) o, en una esquina, un cuarto de
    // círculo (30°) con más radio para que los botones no se encimen.
    final step = corner ? pi / 6 : pi / 3;
    if (corner) r = max(r, (button + 6) / (2 * sin(step / 2)));
    // En el sentido en que el chile (el primero) quede más arriba.
    final sign = sin(open - 1.5 * step) <= sin(open + 1.5 * step) ? 1 : -1;
    angles = [for (var k = 0; k < 4; k++) open + sign * (k - 1.5) * step];
  }
  return [
    for (final t in angles)
      Offset(
        (center.dx + cos(t) * r).clamp(bounds.left + button / 2,
            max(bounds.left, bounds.right - button / 2)),
        (center.dy + sin(t) * r).clamp(bounds.top + button / 2,
            max(bounds.top, bounds.bottom - button / 2)),
      ),
  ];
}

class _RadialMarks extends StatefulWidget {
  const _RadialMarks({
    required this.anchor,
    required this.current,
    required this.onToggle,
  });

  final Rect anchor;
  final Set<Mark> Function() current;
  final void Function(Mark) onToggle;

  @override
  State<_RadialMarks> createState() => _RadialMarksState();
}

class _RadialMarksState extends State<_RadialMarks> {
  @override
  Widget build(BuildContext context) {
    const btn = 52.0;
    const margin = 6.0;
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final a = widget.anchor;
    final center = a.center;
    final positions = radialMarkPositions(
      center: center,
      tile: a.shortestSide,
      button: btn,
      bounds: Rect.fromLTRB(
        margin + pad.left,
        margin + pad.top,
        size.width - margin - pad.right,
        size.height - margin - pad.bottom,
      ),
    );

    final marks = widget.current();
    // Material transparente: da el estilo de texto que un diálogo no trae.
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          // Resalta la olla que se está anotando.
          Positioned.fromRect(
            rect: a.inflate(2),
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: Pal.marigold, width: 3),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
          for (final (k, m) in Mark.values.indexed)
            Positioned(
              left: positions[k].dx - btn / 2,
              top: positions[k].dy - btn / 2,
              width: btn,
              height: btn,
              child: _MarkButton(
                mark: m,
                active: marks.contains(m),
                onTap: () {
                  // Pone o quita la nota y cierra el menú.
                  widget.onToggle(m);
                  Navigator.of(context).pop();
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _MarkButton extends StatelessWidget {
  const _MarkButton({
    required this.mark,
    required this.active,
    required this.onTap,
  });

  final Mark mark;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final value = Mark.values.indexOf(mark); // 0 chile, 1-3 ingredientes
    return Semantics(
      button: true,
      toggled: active,
      label: value == 0
          ? 'Nota: posible chile'
          : 'Nota: posible ${valueName(value)} (vale $value)',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active ? const Color(0xFFFFE6A8) : Pal.cream,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: active ? Pal.marigold : const Color(0x33000000),
                    width: active ? 3.5 : 1.5,
                  ),
                  boxShadow: const [
                    BoxShadow(
                        color: Color(0x55000000),
                        blurRadius: 6,
                        offset: Offset(0, 2)),
                  ],
                ),
                child: SizedBox(
                  width: 34,
                  height: 34,
                  child: CustomPaint(painter: foodPainter(value)),
                ),
              ),
            ),
            // Palomita si la nota ya está puesta (tocar de nuevo la quita).
            if (active)
              Positioned(
                right: -2,
                top: -2,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: Pal.marigold,
                    shape: BoxShape.circle,
                    border: Border.all(color: Pal.cream, width: 2),
                  ),
                  child: const Icon(Icons.check, size: 13, color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
