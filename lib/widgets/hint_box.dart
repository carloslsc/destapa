import 'dart:math';

import 'package:flutter/material.dart';

import '../palette.dart';
import 'food_painters.dart';
import '../fonts.dart';

/// Nombre de cada nivel de peligro, para lectores de pantalla.
const dangerName = ['sin riesgo', 'riesgo bajo', 'riesgo medio', 'riesgo alto'];

/// Pista de una fila o columna.
///
/// El fondo se colorea según el peligro de la línea (cuántos chiles tiene).
/// La suma va
/// dentro de una olla ([_SumGlyph]) y los chiles se cuentan junto a un chile
/// ([_BombGlyph]); los objetos conservan sus colores y el peligro solo pinta
/// el fondo.
class HintBox extends StatelessWidget {
  const HintBox({
    super.key,
    required this.sum,
    required this.bombs,
    required this.label,
  });

  final int sum;
  final int bombs;
  final String label;

  @override
  Widget build(BuildContext context) {
    final bg = Pal.danger(bombs);
    final ink = Pal.dangerInk(bombs);
    return LayoutBuilder(builder: (context, cons) {
      final s = cons.maxWidth;
      return Semantics(
        label: label,
        excludeSemantics: true,
        child: Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(s * 0.22),
            border: Border.all(color: const Color(0xCCFFFFFF), width: 2),
            boxShadow: const [
              BoxShadow(color: Color(0x40000000), offset: Offset(0, 2)),
            ],
          ),
          child: Column(
            children: [
              Expanded(
                flex: 11,
                child: Align(
                  alignment: const Alignment(0, 0.4),
                  child: _SumGlyph(sum: sum, size: s),
                ),
              ),
              Expanded(
                flex: 9,
                // Con 4 o 5 chiles en dos filas, en pistas muy chicas se
                // reduce un poco para no salirse.
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _BombGlyph(bombs: bombs, size: s, ink: ink),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}

/// Suma de la línea, escrita sobre una olla vista de lado.
class _SumGlyph extends StatelessWidget {
  const _SumGlyph({required this.sum, required this.size});

  final int sum;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size * 0.74,
      height: size * 0.5,
      child: Stack(
        children: [
          const Positioned.fill(child: CustomPaint(painter: PotSidePainter())),
          Align(
            alignment: const Alignment(0, 0.88),
            child: Text(
              '$sum',
              style: GameFonts.display(
                color: Pal.cream,
                fontSize: size * 0.21,
                height: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Chiles de la línea: un chile dibujado por cada uno (en una fila hasta 3;
/// con 4 o 5, en dos filas). Sin chiles, el chile con la señal de prohibido
/// encima: se distingue por la forma, sin depender del color.
class _BombGlyph extends StatelessWidget {
  const _BombGlyph(
      {required this.bombs, required this.size, required this.ink});

  final int bombs;
  final double size;
  final Color ink;

  Widget _chile(double s) => SizedBox(
        width: s,
        height: s,
        child: const CustomPaint(painter: ChilePainter()),
      );

  @override
  Widget build(BuildContext context) {
    // Franja crema detrás: los chiles rojos resaltan sobre cualquier color
    // de pista, incluso la roja.
    Widget pill(Widget child) => Container(
          padding: EdgeInsets.symmetric(
              horizontal: size * 0.05, vertical: size * 0.015),
          decoration: BoxDecoration(
            color: const Color(0xEBFFF4E0),
            borderRadius: BorderRadius.circular(size * 0.12),
          ),
          child: child,
        );

    if (bombs <= 0) {
      // Sin chiles: el chile con la señal de prohibido encima.
      final s = size * 0.3;
      return pill(SizedBox(
        width: s,
        height: s,
        child: Stack(
          children: [
            Padding(padding: EdgeInsets.all(s * 0.12), child: _chile(s)),
            const Positioned.fill(
                child: CustomPaint(painter: _NoSignPainter())),
          ],
        ),
      ));
    }
    final s = switch (bombs) {
      1 => size * 0.28,
      2 => size * 0.26,
      3 => size * 0.23,
      _ => size * 0.19,
    };
    Widget row(int n) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [for (var k = 0; k < n; k++) _chile(s)],
        );
    if (bombs <= 3) return pill(row(bombs));
    return pill(Column(
      mainAxisSize: MainAxisSize.min,
      children: [row(bombs - 2), row(2)],
    ));
  }
}

/// Señal de prohibido (círculo rojo cruzado) que va encima del chile en
/// "sin chiles".
class _NoSignPainter extends CustomPainter {
  const _NoSignPainter();

  @override
  void paint(Canvas c, Size s) {
    final ctr = s.center(Offset.zero);
    final r = s.shortestSide / 2 * 0.86;
    final w = r * 0.2;
    final red = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..color = const Color(0xFFD7262E);
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w + 2.2
      ..color = const Color(0xFFFFF4E0);
    // La raya va de arriba a la izquierda hacia abajo a la derecha.
    final d = Offset(cos(pi / 4), sin(pi / 4)) * (r - w / 2);
    for (final p in [outline, red]) {
      c.drawCircle(ctr, r, p);
      c.drawLine(ctr - d, ctr + d, p);
    }
  }

  @override
  bool shouldRepaint(covariant _NoSignPainter old) => false;
}
