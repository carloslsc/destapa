import 'dart:math';

import 'package:flutter/material.dart';

/// Medidas del tablero: una mesa de madera vista desde arriba (con su canto
/// al frente) y un mantel de rayas encima. Las ollas van sobre el mantel.
class TableLayout {
  /// Grueso del canto de la mesa que se ve al frente (abajo).
  static const front = 12.0;

  /// Madera que se ve a los lados del mantel.
  static const side = 12.0;

  /// Madera que se ve arriba y abajo, más allá de los flecos.
  static const end = 8.0;

  /// Largo de los flecos.
  static const fringe = 7.0;

  /// Margen de tela alrededor de las ollas.
  static const inset = 6.0;

  static const _clothV = end + fringe;

  /// Espacio entre el borde del tablero y la cuadrícula de ollas.
  static const padding = EdgeInsets.fromLTRB(
    side + inset,
    _clothV + inset + 2,
    side + inset,
    front + _clothV + inset + 2,
  );
}

/// Dibuja la mesa y el mantel. No cambia nunca: se pinta una vez.
class TablePainter extends CustomPainter {
  const TablePainter();

  // Madera de nogal, cálida.
  static const _woodLight = Color(0xFFA9683B);
  static const _wood = Color(0xFF87502B);
  static const _woodDark = Color(0xFF4A2711);
  static const _frontTop = Color(0xFF7A4524);
  static const _frontBottom = Color(0xFF55301A);

  // Tela y rayas de sarape (vivas pero sin competir con las pistas).
  static const _cloth = Color(0xFFF7EEDD);
  static const _hem = Color(0xFFE6D3B3);
  static const _fringe = Color(0xFFEADBC0);
  static const _fringeDark = Color(0xFFCDB792);
  static const _bands = [
    Color(0xFFEC8FAE), // rosa mexicano
    Color(0xFF6FC3B8), // turquesa
    Color(0xFFF2C35B), // amarillo maíz
    Color(0xFFF09A6B), // naranja
    Color(0xFFB79AD6), // lila
  ];

  @override
  void paint(Canvas c, Size s) {
    final w = s.width;
    final h = s.height;
    const r = Radius.circular(14);
    final top = Rect.fromLTRB(0, 0, w, h - TableLayout.front);

    // Sombra de la mesa sobre el piso.
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTRB(4, 8, w - 4, h + 2), r),
      Paint()
        ..color = const Color(0x59000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );

    // Canto de la mesa, al frente.
    c.drawRRect(
      RRect.fromRectAndRadius(
          Rect.fromLTRB(0, h - TableLayout.front - 16, w, h), r),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_frontTop, _frontBottom],
        ).createShader(Rect.fromLTRB(0, h - TableLayout.front, w, h)),
    );

    // Cubierta de madera.
    final topR = RRect.fromRectAndRadius(top, r);
    c.save();
    c.clipRRect(topR);
    _planks(c, top);
    c.restore();
    // Bisel: luz arriba, sombra abajo.
    c.drawRRect(
      topR.deflate(1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x66FFE2C0), Color(0x00FFFFFF), Color(0x66000000)],
        ).createShader(top),
    );

    // Mantel.
    final cloth = Rect.fromLTRB(
      TableLayout.side,
      TableLayout.end + TableLayout.fringe,
      w - TableLayout.side,
      h - TableLayout.front - TableLayout.end - TableLayout.fringe,
    );
    _fringes(c, cloth);
    // Sombra del mantel sobre la madera.
    c.drawRect(
      cloth.shift(const Offset(1, 3)),
      Paint()
        ..color = const Color(0x66000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.5),
    );
    c.save();
    c.clipRect(cloth);
    _clothFabric(c, cloth);
    c.restore();
  }

  /// Tablones verticales con veta y nudos.
  void _planks(Canvas c, Rect top) {
    c.drawRect(
      top,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_woodLight, _wood, _woodLight, _wood],
          stops: [0, 0.4, 0.7, 1],
        ).createShader(top),
    );
    final planks = max(4, (top.width / 64).round());
    final pw = top.width / planks;
    final grain = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var p = 0; p < planks; p++) {
      final x0 = top.left + p * pw;
      // Cada tablón con un tono un poco distinto.
      c.drawRect(
        Rect.fromLTWH(x0, top.top, pw, top.height),
        Paint()
          ..color = (p.isEven ? Colors.white : Colors.black)
              .withValues(alpha: 0.03 + 0.02 * (p % 3)),
      );
      // Veta: líneas onduladas a lo largo del tablón.
      for (var g = 0; g < 6; g++) {
        final gx = x0 + pw * (0.12 + 0.15 * g) + _hash(p, g) * 4;
        final path = Path()..moveTo(gx, top.top);
        for (var y = top.top; y <= top.bottom; y += 6) {
          path.lineTo(
              gx + sin(y / (18 + 7 * _hash(g, p)) + p * 1.7 + g) * 1.6, y);
        }
        grain.color =
            _woodDark.withValues(alpha: 0.18 + 0.14 * _hash(g, p + 3));
        c.drawPath(path, grain);
      }
      // Junta entre tablones.
      if (p > 0) {
        c.drawRect(Rect.fromLTWH(x0 - 1, top.top, 1.5, top.height),
            Paint()..color = const Color(0x5A3A1D0B));
        c.drawRect(Rect.fromLTWH(x0 + 0.5, top.top, 1, top.height),
            Paint()..color = const Color(0x22FFE2C0));
      }
    }
  }

  /// Flecos arriba y abajo: hilos en grupos con un nudito.
  void _fringes(Canvas c, Rect cloth) {
    final thread = Paint()
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final knot = Paint()..color = _fringeDark;
    for (var x = cloth.left + 5; x < cloth.right - 3; x += 6) {
      final k = ((x - cloth.left) / 6).floor();
      final sway = (_hash(k, 7) - 0.5) * 2.4;
      for (final (y0, dir) in [(cloth.top, -1.0), (cloth.bottom, 1.0)]) {
        final len =
            TableLayout.fringe * (0.8 + 0.25 * _hash(k, dir > 0 ? 2 : 5));
        for (final dx in [-1.2, 1.2]) {
          thread.color = dx < 0 ? _fringe : _fringeDark;
          c.drawLine(Offset(x + dx * 0.6, y0),
              Offset(x + dx + sway, y0 + dir * len), thread);
        }
        c.drawCircle(Offset(x, y0 + dir * 1.6), 1.5, knot);
      }
    }
  }

  /// Tela: base crema, rayas de sarape, tejido fino, pliegues y dobladillo.
  void _clothFabric(Canvas c, Rect r) {
    c.drawRect(r, Paint()..color = _cloth);

    // Grupos de rayas: banda ancha con filetes de colores a los lados.
    const unit = 54.0;
    var y = r.top + 12;
    var k = 0;
    while (y < r.bottom) {
      final main = _bands[k % _bands.length];
      final a = _bands[(k + 2) % _bands.length];
      final b = _bands[(k + 3) % _bands.length];
      void band(double top, double hgt, Color col) => c.drawRect(
          Rect.fromLTWH(r.left, top, r.width, hgt), Paint()..color = col);
      band(y, 2, a);
      band(y + 4, 3, b);
      band(y + 9, 13, main);
      // Grequita de puntos sobre la banda ancha.
      final dot = Paint()..color = _cloth.withValues(alpha: 0.75);
      for (var x = r.left + 6.0 + (k.isEven ? 0 : 5); x < r.right; x += 10) {
        c.drawCircle(Offset(x, y + 15.5), 1.4, dot);
      }
      band(y + 24, 3, b);
      band(y + 29, 2, a);
      y += unit;
      k++;
    }

    // Tejido: hilos finos en las dos direcciones.
    final weave = Paint()
      ..color = const Color(0x0F3B2314)
      ..strokeWidth = 0.7;
    for (var x = r.left; x < r.right; x += 3) {
      c.drawLine(Offset(x, r.top), Offset(x, r.bottom), weave);
    }
    weave.color = const Color(0x0CFFFFFF);
    for (var yy = r.top; yy < r.bottom; yy += 3) {
      c.drawLine(Offset(r.left, yy), Offset(r.right, yy), weave);
    }

    // Pliegues suaves de la tela.
    c.drawRect(
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment(-1, -0.3),
          end: Alignment(1, 0.3),
          colors: [
            Color(0x10000000),
            Color(0x00000000),
            Color(0x14FFFFFF),
            Color(0x00000000),
            Color(0x0D000000),
            Color(0x12FFFFFF),
            Color(0x00000000),
            Color(0x10000000),
          ],
          stops: [0, 0.14, 0.27, 0.42, 0.56, 0.7, 0.85, 1],
        ).createShader(r),
    );

    // Dobladillo arriba y abajo, con puntadas.
    final hem = Paint()..color = _hem;
    c.drawRect(Rect.fromLTWH(r.left, r.top, r.width, 5), hem);
    c.drawRect(Rect.fromLTWH(r.left, r.bottom - 5, r.width, 5), hem);
    final stitch = Paint()
      ..color = const Color(0x803B2314)
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    for (var x = r.left + 3; x < r.right - 3; x += 7) {
      for (final yy in [r.top + 6.5, r.bottom - 6.5]) {
        c.drawLine(Offset(x, yy), Offset(x + 3.5, yy), stitch);
      }
    }
    // Orilla de los lados un poco más oscura (la tela se dobla).
    for (final (x0, x1) in [(r.left, r.left + 4), (r.right, r.right - 4)]) {
      c.drawRect(
        Rect.fromLTRB(min(x0, x1), r.top, max(x0, x1), r.bottom),
        Paint()
          ..shader = LinearGradient(
            begin: x0 < x1 ? Alignment.centerLeft : Alignment.centerRight,
            end: x0 < x1 ? Alignment.centerRight : Alignment.centerLeft,
            colors: const [Color(0x26000000), Color(0x00000000)],
          ).createShader(
              Rect.fromLTRB(min(x0, x1), r.top, max(x0, x1), r.bottom)),
      );
    }
  }

  /// Pseudoaleatorio fijo en [0, 1).
  static double _hash(int i, int seed) {
    final v = sin(i * 127.1 + seed * 311.7) * 43758.5453;
    return v - v.floorToDouble();
  }

  @override
  bool shouldRepaint(covariant TablePainter old) => false;
}
