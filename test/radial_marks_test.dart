import 'dart:ui';

import 'package:destapa/widgets/radial_marks.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Pantalla de teléfono angosta y una olla de 56 px.
  const bounds = Rect.fromLTRB(6, 30, 354, 700);
  const tile = 56.0, button = 52.0;

  List<Offset> at(Offset c) => radialMarkPositions(
      center: c, tile: tile, button: button, bounds: bounds);

  void checkInside(List<Offset> ps) {
    for (final p in ps) {
      expect(p.dx - button / 2, greaterThanOrEqualTo(bounds.left - 1e-9));
      expect(p.dx + button / 2, lessThanOrEqualTo(bounds.right + 1e-9));
      expect(p.dy - button / 2, greaterThanOrEqualTo(bounds.top - 1e-9));
      expect(p.dy + button / 2, lessThanOrEqualTo(bounds.bottom + 1e-9));
    }
  }

  void checkClearOfTile(Offset c, List<Offset> ps) {
    for (final p in ps) {
      // Ningún botón tapa la olla que se anota.
      expect((p - c).distance, greaterThanOrEqualTo(tile / 2 + button / 2));
    }
    for (var i = 0; i < ps.length; i++) {
      for (var j = i + 1; j < ps.length; j++) {
        expect((ps[i] - ps[j]).distance, greaterThanOrEqualTo(button),
            reason: 'botones $i y $j encimados');
      }
    }
  }

  test('Lejos de los bordes: círculo completo con el chile arriba', () {
    const c = Offset(180, 400);
    final ps = at(c);
    checkInside(ps);
    checkClearOfTile(c, ps);
    expect(ps[0].dy, lessThan(c.dy)); // chile arriba
    expect(ps[3].dx, lessThan(c.dx)); // aguacate a la izquierda
  });

  for (final (name, c) in [
    ('columna 1 (borde izquierdo)', const Offset(40, 400)),
    ('borde derecho', const Offset(320, 400)),
    ('borde de arriba', const Offset(180, 60)),
    ('esquina de arriba a la izquierda', const Offset(40, 60)),
    ('esquina de abajo a la derecha', const Offset(320, 670)),
  ]) {
    test('En $name los botones quedan en pantalla, centrados en la olla', () {
      final ps = at(c);
      checkInside(ps);
      checkClearOfTile(c, ps);
    });
  }

  test('En los bordes izquierdo y derecho el chile sigue arriba', () {
    for (final c in [const Offset(40, 400), const Offset(320, 400)]) {
      final ps = at(c);
      final top = ps.reduce((a, b) => a.dy <= b.dy ? a : b);
      expect(ps[0], top);
    }
  });
}
