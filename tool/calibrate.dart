// Mide la dificultad de Destapa simulando partidas con el revisor (un
// jugador cuidadoso que solo ve las pistas y adivina lo menos arriesgado).
//
//     dart run tool/calibrate.dart                 # 1000 partidas por dificultad
//     dart run tool/calibrate.dart 5000
//     dart run tool/calibrate.dart 1000 datos.json # además guarda los datos
//
// Por dificultad y nivel muestra el tablero, el riesgo medido (chiles que
// espera destapar un jugador cuidadoso), cuántas veces tiene que adivinar,
// cuántos premios quedan fuera de las líneas sin chiles (hay que deducirlos)
// y los chiles que destapó de verdad. Luego simula partidas completas con
// corazones. Un jugador real se equivoca más que el revisor: los
// porcentajes son el techo de cada dificultad.

// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:destapa/difficulty.dart';
import 'package:destapa/modes.dart';

/// Premios en ollas cuya fila y columna tienen chiles.
int hiddenPrizes(List<int> b, int n) {
  final row = List.filled(n, false), col = List.filled(n, false);
  for (var i = 0; i < n * n; i++) {
    if (b[i] == 0) {
      row[i ~/ n] = true;
      col[i % n] = true;
    }
  }
  var k = 0;
  for (var i = 0; i < n * n; i++) {
    if (b[i] >= 2 && row[i ~/ n] && col[i % n]) k++;
  }
  return k;
}

void main(List<String> args) {
  final runs = args.isEmpty ? 1000 : int.parse(args.first);
  final jsonPath = args.length > 1 ? args[1] : null;
  final rng = Random(2026);
  const samples = 100;
  final data = <Map<String, Object>>[];

  for (final d in Difficulty.values) {
    print('\n== ${d.title}: empieza con ${d.startHearts} corazones, '
        '+1 cada ${d.heartEvery} niveles (máx. $kMaxHearts) ==');
    print('nivel  tablero                                 riesgo  adivina  '
        'deducir  chiles  tiempo  tapas  comanda');
    final hits = <List<int>>[];
    final levels = <Map<String, Object>>[];
    var expected = 0.0;
    for (var level = 1; level <= kLastLevel; level++) {
      final spec = specFor(level, d.rules);
      var risk = 0.0, guesses = 0, hidden = 0, time = 0, lids = 0;
      var orderHits = 0;
      final h = <int>[];
      for (var k = 0; k < samples; k++) {
        final dealt = dealRated(level, d.rules, rng);
        final b = dealt.board, r = dealt.rating;
        risk += r.risk;
        guesses += r.guesses;
        hidden += hiddenPrizes(b, spec.size);
        h.add(r.hits);
        time += timeLimitFor(dealt, spec.size, d);
        lids += lidsFor(dealt, spec, d);
        orderHits +=
            rateBoard(b, spec.size, order: orderFor(spec, level)).hits;
      }
      hits.add(h);
      final avg = h.reduce((a, b) => a + b) / samples;
      expected += avg;
      levels.add({
        'level': level,
        'size': spec.size,
        'chiles': spec.chiles,
        'prizes': spec.twos + spec.threes,
        'risk': double.parse((risk / samples).toStringAsFixed(3)),
        'guesses': double.parse((guesses / samples).toStringAsFixed(2)),
        'hidden': double.parse((hidden / samples).toStringAsFixed(2)),
        'hits': double.parse(avg.toStringAsFixed(3)),
        'time': (time / samples).round(),
        'lids': double.parse((lids / samples).toStringAsFixed(1)),
        'orderHits': double.parse((orderHits / samples).toStringAsFixed(3)),
      });
      print('${'$level'.padLeft(5)}  ${spec.toString().padRight(39)} '
          '${(risk / samples).toStringAsFixed(2).padLeft(6)}  '
          '${(guesses / samples).toStringAsFixed(1).padLeft(7)}  '
          '${(hidden / samples).toStringAsFixed(1).padLeft(7)}  '
          '${avg.toStringAsFixed(2).padLeft(6)}  '
          '${'${(time / samples).round()} s'.padLeft(6)}  '
          '${(lids / samples).toStringAsFixed(1).padLeft(5)}  '
          '${(orderHits / samples).toStringAsFixed(2).padLeft(7)}');
    }

    var finished = 0;
    var levelsReached = 0;
    final reached = List.filled(kLastLevel + 1, 0);
    for (var run = 0; run < runs; run++) {
      var hearts = d.startHearts;
      var level = 1;
      for (; level <= kLastLevel; level++) {
        hearts -= hits[level - 1][rng.nextInt(samples)];
        if (hearts < 0) break;
        hearts = min(kMaxHearts, hearts + d.heartsFor(level));
      }
      if (level > kLastLevel) finished++;
      final last = min(level, kLastLevel);
      levelsReached += last;
      // Partidas que llegaron al menos a cada nivel.
      for (var l = 1; l <= last; l++) {
        reached[l]++;
      }
    }
    print('Chiles en toda la partida: ${expected.toStringAsFixed(1)} · '
        'terminan los 20 niveles: ${(100 * finished / runs).round()} % · '
        'nivel promedio alcanzado: ${(levelsReached / runs).toStringAsFixed(1)}');
    data.add({
      'id': d.name,
      'title': d.title,
      'startHearts': d.startHearts,
      'heartEvery': d.heartEvery,
      'finished': double.parse((100 * finished / runs).toStringAsFixed(1)),
      'avgLevel': double.parse((levelsReached / runs).toStringAsFixed(2)),
      'reached': [
        for (var l = 1; l <= kLastLevel; l++)
          double.parse((100 * reached[l] / runs).toStringAsFixed(1))
      ],
      'levels': levels,
    });
  }
  if (jsonPath != null) {
    File(jsonPath).writeAsStringSync(
        const JsonEncoder.withIndent(' ').convert({'difficulties': data}));
    print('\nDatos guardados en $jsonPath');
  }
}
