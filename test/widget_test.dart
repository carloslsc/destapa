import 'dart:math';

import 'package:destapa/game_logic.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Al perder se destapan todas las casillas, bombas primero', () {
    final game = Game(random: Random(7))..newRound();
    final bomb = game.board.indexOf(0);
    expect(game.flip(bomb), 0);
    expect(game.status, RoundStatus.lost);
    expect(game.open.every((o) => o), isTrue);

    final bombs = [
      for (var i = 0; i < 25; i++)
        if (game.board[i] == 0 && i != bomb) i
    ];
    for (final b in bombs) {
      expect(game.revealOrder[b]! < bombs.length, isTrue);
    }
  });

  test('Ganar suma las monedas y sube de nivel', () {
    final game = Game(random: Random(3))..newRound();
    for (var i = 0; i < 25; i++) {
      if (game.board[i] >= 2) game.flip(i);
    }
    expect(game.status, RoundStatus.won);
    expect(game.total, greaterThan(0));
    expect(game.nextLevel, 2);
  });

  test('Completar una fila: todas sus ollas sin chile destapadas', () {
    final game = Game(random: Random(1))..newRound();
    // Columna 0 de puros chiles; fila 0 = chile, 1, 2, chile, 3.
    game.board = List.filled(25, 1);
    for (final k in [0, 5, 10, 15, 20]) {
      game.board[k] = 0;
    }
    game.board[2] = 2;
    game.board[3] = 0;
    game.board[4] = 3;
    game.board[12] = 3; // para que la ronda no se gane antes de tiempo

    game.flip(1);
    expect(game.justCompleted, isEmpty);
    game.flip(2);
    expect(game.justCompleted, isEmpty);
    game.flip(4);
    expect(game.justCompleted, [0]); // fila 0, sin la columna de chiles
    expect(game.playing, isTrue);

    game.flip(6);
    expect(game.justCompleted, isEmpty);
  });

  test('Una olla puede completar su fila y su columna a la vez', () {
    final game = Game(random: Random(1))..newRound();
    game.board = List.filled(25, 1);
    game.board[24] = 3; // la ronda sigue mientras falte este 3
    for (final k in [1, 2, 3, 4, 5, 10, 15, 20]) {
      game.flip(k);
    }
    expect(game.justCompleted, isEmpty);
    game.flip(0);
    expect(game.justCompleted, unorderedEquals([0, 5]));
  });

  test('Empezar de cero regresa al nivel 1 con el sazón total en 0', () {
    final game = Game(random: Random(5))
      ..level = 6
      ..total = 350
      ..newRound();
    expect(game.hasProgress, isTrue);
    game.restart();
    expect(game.level, 1);
    expect(game.total, 0);
    expect(game.playing, isTrue);
    expect(game.open.every((o) => !o), isTrue);
    expect(game.hasProgress, isFalse);
  });
}
