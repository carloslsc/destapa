import 'dart:math';

import 'package:destapa/game_logic.dart';
import 'package:destapa/scores.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Partida con un tablero fijo de 5×5 (nivel 6).
Game withBoard(List<int> board,
    {int hearts = 0,
    Difficulty d = Difficulty.maestro,
    GameMode mode = GameMode.clasico,
    Map<String, Object> extra = const {}}) {
  final g = Game(random: Random(1), difficulty: d, mode: mode);
  expect(
      g.restore({
        'level': 6,
        'total': 0,
        'hearts': hearts,
        'size': 5,
        'board': board,
        ...extra,
      }),
      isTrue);
  return g;
}

void main() {
  group('Tableros y dificultad', () {
    test('El tablero crece de 4×4 a 7×7 en los 20 niveles', () {
      expect([
        for (var l = 1; l <= 20; l++) boardSizeFor(l)
      ], [
        for (final n in [4, 5, 6, 7]) ...List.filled(5, n),
      ]);
    });

    test('Los tableros al azar siempre cumplen la fórmula', () {
      final rng = Random(4);
      for (final d in Difficulty.values) {
        for (var level = 1; level <= kLastLevel; level++) {
          final spec = specFor(level, d.rules);
          final b = dealBoard(level, d.rules, rng);
          expect(b.length, spec.cells);
          expect(b.where((v) => v == 0).length, spec.chiles);
          expect(b.where((v) => v == 2).length, spec.twos);
          expect(b.where((v) => v == 3).length, spec.threes);
        }
      }
    });

    test('Ningún tablero se resuelve solo con las líneas sin chiles', () {
      final rng = Random(12);
      for (final d in Difficulty.values) {
        for (var level = 1; level <= kLastLevel; level++) {
          for (var k = 0; k < 5; k++) {
            final b = dealBoard(level, d.rules, rng);
            expect(hasHiddenPrize(b, boardSizeFor(level)), isTrue,
                reason: '${d.name} nivel $level');
          }
        }
      }
      // Un tablero con todos los premios en líneas sin chiles no cumple.
      expect(
          hasHiddenPrize([
            0, 0, 1, 1, //
            0, 0, 1, 1, //
            1, 1, 2, 3, //
            1, 1, 1, 1, //
          ], 4),
          isFalse);
    });

    test('En cada tamaño, cada nivel trae más chiles o premios', () {
      for (final d in Difficulty.values) {
        for (var level = 2; level <= kLastLevel; level++) {
          if (boardSizeFor(level) != boardSizeFor(level - 1)) continue;
          final (c0, k0) = d.rules.levels[level - 2];
          final (c1, k1) = d.rules.levels[level - 1];
          expect(c1 >= c0 && k1 >= k0 && c1 + k1 > c0 + k0, isTrue,
              reason: '${d.name} nivel $level');
        }
      }
    });

    test('Cada dificultad tiene más chiles que la anterior', () {
      for (var level = 1; level <= kLastLevel; level++) {
        final chiles = [
          for (final d in Difficulty.values) specFor(level, d.rules).chiles
        ];
        for (var k = 1; k < chiles.length; k++) {
          expect(chiles[k], greaterThanOrEqualTo(chiles[k - 1]));
        }
      }
    });

    test('Corazones iniciales y cada cuántos niveles se gana uno', () {
      expect([for (final d in Difficulty.values) d.startHearts], [2, 1, 1, 0]);
      expect([for (final d in Difficulty.values) d.heartEvery], [3, 3, 4, 4]);
    });

    test('El revisor resuelve sin riesgo un tablero que se deduce', () {
      // Sin chiles: todas las ollas son seguras.
      final r = rateBoard(List.filled(16, 1)..[5] = 3, 4);
      expect(r.risk, 0);
      expect(r.guesses, 0);
      expect(r.hits, 0);
    });

    test('El revisor siempre termina y mide un riesgo entre 0 y los chiles',
        () {
      final rng = Random(9);
      for (var level = 16; level <= 20; level++) {
        final spec = specFor(level, Difficulty.maestro.rules);
        for (var k = 0; k < 10; k++) {
          final r = rateBoard(randomBoard(spec, rng), spec.size);
          expect(r.risk, inInclusiveRange(0, spec.chiles));
          expect(r.hits, lessThanOrEqualTo(spec.chiles));
        }
      }
    });
  });

  group('Corazones', () {
    final board = [
      0, 1, 2, 1, 1, //
      1, 1, 1, 1, 1, //
      1, 1, 3, 1, 0, //
      1, 1, 1, 1, 1, //
      1, 1, 1, 1, 1, //
    ];

    test('Con corazón, un chile quita uno y se sigue en el tablero', () {
      final g = withBoard(board, hearts: 2, d: Difficulty.aprendiz);
      expect(g.flip(0), 0);
      expect(g.playing, isTrue);
      expect(g.hearts, 1);
      expect(g.hits, {0});
      expect(g.open.where((o) => o).length, 1);
    });

    test('Sin corazones, un chile termina la partida y destapa todo', () {
      final g = withBoard(board);
      g.flip(2);
      expect(g.flip(14), 0);
      expect(g.status, RoundStatus.lost);
      expect(g.runOver, isTrue);
      expect(g.open.every((o) => o), isTrue);
      // Primero se destapan los chiles que faltaban.
      expect(g.revealOrder[0], 0);
    });

    test('Superar el nivel suma el sazón y da corazones según la regla', () {
      // Aprendiz: un corazón al superar el nivel 6 (cada 3).
      final g = withBoard(board, hearts: 2, d: Difficulty.aprendiz);
      g.flip(2);
      g.flip(12);
      expect(g.status, RoundStatus.won);
      expect(g.total, 6);
      expect(g.heartsGained, 1);
      expect(g.hearts, 3);
      g.nextRound();
      expect(g.level, 7);
      expect(g.size, 5);
      expect(g.playing, isTrue);
    });

    test('Nunca se pasa de 5 corazones', () {
      final g = withBoard(board, hearts: 5, d: Difficulty.aprendiz);
      g.flip(2);
      g.flip(12);
      expect(g.heartsGained, 0);
      expect(g.hearts, 5);
    });

    test('Al superar el nivel 20 la partida está completa', () {
      final g = Game(random: Random(2), difficulty: Difficulty.taquero);
      expect(g.restore({'level': 20, 'total': 500, 'hearts': 1}), isTrue);
      expect(g.size, 7);
      for (var i = 0; i < g.board.length; i++) {
        if (g.board[i] >= 2) g.flip(i);
      }
      expect(g.finished, isTrue);
      expect(g.runOver, isTrue);
      expect(g.total, greaterThan(500));
      g.nextRound(); // partida nueva
      expect(g.level, 1);
      expect(g.total, 0);
      expect(g.hearts, Difficulty.taquero.startHearts);
    });

    test('Partida nueva: nivel 1, sazón en 0 y corazones iniciales', () {
      final g = Game(random: Random(5), difficulty: Difficulty.aprendiz)
        ..level = 6
        ..total = 350
        ..hearts = 4
        ..newRound();
      expect(g.hasProgress, isTrue);
      g.restart();
      expect(g.level, 1);
      expect(g.size, 4);
      expect(g.total, 0);
      expect(g.hearts, 2);
      expect(g.open.every((o) => !o), isTrue);
      expect(g.hasProgress, isFalse);
    });
  });

  group('Tipos de juego', () {
    // Fila 0: elote; fila 2: aguacate. Dos chiles.
    final board = [
      0, 1, 2, 1, 1, //
      1, 1, 1, 1, 1, //
      1, 1, 3, 1, 0, //
      1, 1, 1, 1, 1, //
      1, 1, 1, 1, 1, //
    ];

    test('Contrarreloj: el tiempo corre y al acabarse cuesta un corazón', () {
      final g = withBoard(board,
          hearts: 1,
          mode: GameMode.contrarreloj,
          extra: {'timeLimit': 30, 'timeLeft': 30.0});
      g.tick(10);
      expect(g.timeLeft, 20);
      g.tick(25);
      expect(g.penalty, Penalty.time);
      expect(g.hearts, 0);
      expect(g.playing, isTrue);
      expect(g.timeLeft, 15); // la mitad del tiempo del nivel
      g.tick(15);
      expect(g.status, RoundStatus.lost);
      expect(g.message, contains('Se acabó el tiempo'));
    });

    test('Contrarreloj: el tiempo que sobra se vuelve sazón', () {
      final g = withBoard(board,
          mode: GameMode.contrarreloj,
          extra: {'timeLimit': 30, 'timeLeft': 30.0});
      g.tick(5.5);
      g.flip(2);
      g.flip(12);
      expect(g.status, RoundStatus.won);
      expect(g.bonus, 24 * 6); // 24 s completos × nivel 6
      expect(g.total, 6 + 24 * 6);
    });

    test('Contrarreloj: completar una línea da 3 segundos', () {
      final g = withBoard(List.filled(25, 1)..[24] = 3,
          mode: GameMode.contrarreloj,
          extra: {'timeLimit': 30, 'timeLeft': 20.0});
      for (final k in [0, 1, 2, 3]) {
        g.flip(k);
      }
      expect(g.timeLeft, 20);
      g.flip(4); // completa la fila 0 (y no su columna)
      expect(g.timeLeft, 20 + kLineBonusSeconds);
    });

    test('Contrarreloj: el tiempo sale del revisor con 0.2 de dificultad', () {
      final safe = List.filled(16, 1)..[5] = 3;
      final rating = rateBoard(safe, 4);
      final t =
          timeLimitFor((board: safe, rating: rating), 4, Difficulty.cocinero);
      expect(t, max(15, (1.05 * (6 + 1.2 * rating.opens + 8 * 0.2)).round()));
      // Las dificultades fáciles dan más tiempo.
      final easy =
          timeLimitFor((board: safe, rating: rating), 4, Difficulty.aprendiz);
      final hard =
          timeLimitFor((board: safe, rating: rating), 4, Difficulty.maestro);
      expect(easy, greaterThan(hard));
    });

    test('La comanda se gana al completar el pedido', () {
      final b = List.of(board)..[20] = 2; // otro elote
      final g = withBoard(b, mode: GameMode.comanda, extra: {
        'order': [1, 1]
      });
      g.flip(2);
      expect(g.playing, isTrue);
      g.flip(12);
      // Falta un elote por destapar, pero la comanda ya está lista.
      expect(g.status, RoundStatus.won);
    });

    test('La comanda pide más conforme avanzan los niveles', () {
      const spec = LevelSpec(5, 6, 6, 4);
      final first = orderFor(spec, 6), last = orderFor(spec, 10);
      expect(first, (3, 2));
      expect(last, (6, 4));
    });

    test('Tapas contadas: sin tapas cuesta un corazón y dan 3 más', () {
      final g = withBoard(board,
          hearts: 1, mode: GameMode.tapas, extra: {'lids': 2, 'lidsLeft': 2});
      g.flip(1);
      expect(g.lidsLeft, 1);
      g.flip(3);
      expect(g.penalty, Penalty.lids);
      expect(g.hearts, 0);
      expect(g.lidsLeft, kExtraLids);
      g.flip(2);
      g.flip(12);
      expect(g.status, RoundStatus.won);
      expect(g.bonus, 1 * 6 * 2); // 1 tapa sobrante × nivel 6 × 2
    });

    test('Tapas contadas: sin tapas ni corazones termina la partida', () {
      final g = withBoard(board,
          mode: GameMode.tapas, extra: {'lids': 1, 'lidsLeft': 1});
      g.flip(1);
      expect(g.status, RoundStatus.lost);
      expect(g.message, contains('Se acabaron las tapas'));
    });

    test('Fiesta sin fin: después del nivel 20 sigue con más chiles', () {
      final g = Game(
          random: Random(4),
          difficulty: Difficulty.taquero,
          mode: GameMode.fiesta);
      expect(g.restore({'level': 20, 'total': 0, 'hearts': 1}), isTrue);
      for (var i = 0; i < g.board.length; i++) {
        if (g.board[i] >= 2) g.flip(i);
      }
      expect(g.status, RoundStatus.won);
      expect(g.finished, isFalse);
      g.nextRound();
      expect(g.level, 21);
      expect(g.size, 7);
      final c20 = specFor(20, Difficulty.taquero.rules).chiles;
      expect(g.board.where((v) => v == 0).length, c20 + 1);
      // Sube nivel tras nivel hasta llenar el tablero, y ahí se queda.
      int chiles(int l) => specFor(l, Difficulty.taquero.rules).chiles;
      expect(chiles(25), greaterThan(chiles(22)));
      expect(chiles(60), chiles(40));
      final top = specFor(60, Difficulty.taquero.rules);
      expect(top.chiles + top.twos + top.threes, lessThanOrEqualTo(49 - 8));
    });

    test('El reloj y las tapas se guardan con la partida', () {
      final g = withBoard(board,
          mode: GameMode.tapas,
          extra: {'lids': 9, 'lidsLeft': 9, 'timeLimit': 50, 'timeLeft': 12.5});
      g.flip(1);
      final copy = Game(mode: GameMode.tapas);
      expect(copy.restore(g.toJson()), isTrue);
      expect(copy.lids, 9);
      expect(copy.lidsLeft, 8);
      expect(copy.timeLeft, 12.5);
    });
  });

  group('Líneas', () {
    test('Completar una fila: todas sus ollas sin chile destapadas', () {
      // Columna 0 de puros chiles; fila 0 = chile, 1, 2, chile, 3.
      final b = List.filled(25, 1);
      for (final k in [0, 5, 10, 15, 20]) {
        b[k] = 0;
      }
      b[2] = 2;
      b[3] = 0;
      b[4] = 3;
      b[12] = 3; // para que la ronda no se gane antes de tiempo
      final g = withBoard(b);

      g.flip(1);
      expect(g.justCompleted, isEmpty);
      g.flip(2);
      expect(g.justCompleted, isEmpty);
      g.flip(4);
      expect(g.justCompleted, [0]); // fila 0, sin la columna de chiles
      expect(g.playing, isTrue);

      g.flip(6);
      expect(g.justCompleted, isEmpty);
    });

    test('Una olla puede completar su fila y su columna a la vez', () {
      final g = withBoard(List.filled(25, 1)..[24] = 3);
      for (final k in [1, 2, 3, 4, 5, 10, 15, 20]) {
        g.flip(k);
      }
      expect(g.justCompleted, isEmpty);
      g.flip(0);
      expect(g.justCompleted, unorderedEquals([0, 5]));
    });

    test('En 7×7 las columnas se numeran después de las 7 filas', () {
      final g = Game(random: Random(3));
      g.restore({
        'level': 16,
        'total': 0,
        'hearts': 0,
        'size': 7,
        'board': List.filled(49, 1)..[48] = 3,
      });
      for (var r = 1; r < 7; r++) {
        g.flip(r * 7);
      }
      g.flip(0);
      expect(g.justCompleted, [7]); // columna 0
    });
  });

  group('Guardar y retomar', () {
    test('A media ronda se guarda el tablero y se retoma igual', () {
      final g = Game(random: Random(8), difficulty: Difficulty.cocinero)
        ..level = 12
        ..total = 77
        ..newRound();
      final one = g.board.indexOf(1);
      g.flip(one);
      final copy = Game(difficulty: Difficulty.cocinero);
      expect(copy.restore(g.toJson()), isTrue);
      expect(copy.level, 12);
      expect(copy.size, 6);
      expect(copy.board, g.board);
      expect(copy.open, g.open);
      expect(copy.total, 77);
      expect(copy.round, 1);
    });

    test('Datos dañados no se retoman', () {
      final g = Game();
      expect(g.restore({'level': 'x'}), isFalse);
      expect(g.restore({'level': 99, 'total': 0, 'hearts': 0}), isFalse);
    });

    test('Los miles se separan con comas', () {
      expect(formatScore(0), '0');
      expect(formatScore(999), '999');
      expect(formatScore(1000), '1,000');
      expect(formatScore(1234567), '1,234,567');
    });
  });

  group('Puntajes', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('Se ordenan de mayor a menor y se guardan los 10 mejores', () async {
      ScoreEntry e(int s) => ScoreEntry(
          score: s, level: 5, finished: false, date: DateTime(2026, 12, 13));
      expect(await Scores.add(GameMode.clasico, Difficulty.aprendiz, e(50)), 1);
      expect(await Scores.add(GameMode.clasico, Difficulty.aprendiz, e(80)), 1);
      expect(await Scores.add(GameMode.clasico, Difficulty.aprendiz, e(60)), 2);
      for (var k = 0; k < 8; k++) {
        await Scores.add(GameMode.clasico, Difficulty.aprendiz, e(100 + k));
      }
      // Ya hay 10 mejores que 40: no entra.
      expect(await Scores.add(GameMode.clasico, Difficulty.aprendiz, e(40)),
          isNull);
      final list = await Scores.load(GameMode.clasico, Difficulty.aprendiz);
      expect(list.length, Scores.keep);
      expect(list.first.score, 107);
      // Cada dificultad tiene su propia lista.
      expect(await Scores.load(GameMode.clasico, Difficulty.maestro), isEmpty);
      // Y cada tipo de juego también.
      expect(await Scores.load(GameMode.contrarreloj, Difficulty.aprendiz),
          isEmpty);
    });
  });
}
