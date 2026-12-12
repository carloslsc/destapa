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
  /// Posición de cada marca alrededor de la casilla (ángulo en radianes):
  /// chile arriba y luego 1, 2 y 3 en el sentido del reloj.
  static const _items = [
    (Mark.bomb, -pi / 2),
    (Mark.one, 0.0),
    (Mark.two, pi / 2),
    (Mark.three, pi),
  ];

  @override
  Widget build(BuildContext context) {
    const btn = 52.0;
    const margin = 6.0;
    final size = MediaQuery.sizeOf(context);
    final a = widget.anchor;
    final r = max(a.shortestSide / 2 + btn / 2 + 8, 58.0);

    // Si la casilla está pegada a un borde, el círculo se corre lo necesario
    // para que todos los botones queden dentro de la pantalla.
    final reach = r + btn / 2 + margin;
    final cx = size.width < reach * 2
        ? size.width / 2
        : a.center.dx.clamp(reach, size.width - reach).toDouble();
    final cy = size.height < reach * 2
        ? size.height / 2
        : a.center.dy.clamp(reach, size.height - reach).toDouble();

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
          for (final (m, angle) in _items)
            Positioned(
              left: cx + cos(angle) * r - btn / 2,
              top: cy + sin(angle) * r - btn / 2,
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
