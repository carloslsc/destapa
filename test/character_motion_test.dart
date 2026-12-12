import 'dart:ui' as ui;

import 'package:destapa/widgets/food_painters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('El saludo levanta solo la mano derecha y se mece', () {
    const quiet = Motion.still;
    expect(quiet.arm(1), (0.0, 0.0));
    const mid = Motion(wave: 0.5);
    expect(mid.arm(-1).$1, 0);
    expect(mid.arm(1).$1, closeTo(1, 1e-9));
    // Al principio y al final del saludo el brazo está abajo.
    expect(const Motion(wave: 0.01).arm(1).$1, lessThan(0.1));
    expect(const Motion(wave: 0.99).arm(1).$1, lessThan(0.1));
  });

  test('En el baile los brazos suben por turnos y el cuerpo se mece', () {
    const m = Motion(dance: 0.375); // vaivén a un lado
    final right = m.arm(1).$1, left = m.arm(-1).$1;
    expect((right - left).abs(), greaterThan(0.5));
    final (lean, hop) = m.sway;
    expect(lean.abs(), greaterThan(0.05));
    expect(hop, lessThanOrEqualTo(0));
    expect(Motion.still.sway, (0.0, 0.0));
  });

  test('Los personajes se dibujan parpadeando, saludando y bailando', () {
    for (final motion in const [
      Motion.still,
      Motion(blink: 0.5),
      Motion(blink: 1),
      Motion(wave: 0.4),
      Motion(dance: 0.6),
    ]) {
      for (var v = 0; v <= 3; v++) {
        final rec = ui.PictureRecorder();
        foodPainter(v, face: true, look: const Offset(1, 0), motion: motion)
            .paint(Canvas(rec), const Size(64, 64));
        rec.endRecording().dispose();
      }
    }
    // El dibujo se repinta solo cuando cambia el movimiento.
    final a = foodPainter(1, face: true, motion: const Motion(blink: 0.5));
    expect(
        a.shouldRepaint(
            foodPainter(1, face: true, motion: const Motion(blink: 0.5))),
        isFalse);
    expect(
        a.shouldRepaint(
            foodPainter(1, face: true, motion: const Motion(blink: 0.6))),
        isTrue);
  });
}
