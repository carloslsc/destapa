import 'dart:math';

import 'difficulty.dart';

/// Tipos de juego. Todos usan los mismos tableros, dificultades y corazones;
/// cambia la meta de cada nivel.
enum GameMode {
  clasico(
    'Clásico',
    'Destapa todos los elotes y aguacates de cada nivel. Cada chile te '
        'quita un corazón.',
    'Destapa todos los elotes y aguacates sin toparte un chile.',
  ),
  contrarreloj(
    'Contrarreloj',
    'Cada nivel tiene su tiempo, según lo difícil que es el tablero. '
        'Completar una fila o columna da 3 segundos más y el tiempo que te '
        'sobra se vuelve sazón. Si se acaba, pierdes un corazón.',
    'Destapa los elotes y aguacates antes de que se acabe el tiempo.',
  ),
  comanda(
    'La comanda',
    'Cada nivel trae un pedido de elotes y aguacates. Al completarlo ganas '
        'el nivel aunque queden ollas tapadas: tú decides cuáles arriesgar.',
    'Completa la comanda: no necesitas destaparlo todo.',
  ),
  tapas(
    'Tapas contadas',
    'Cada tablero te da un número de tapas. Destapa solo lo necesario: las '
        'que sobren se vuelven sazón. Si se acaban, pierdes un corazón y te '
        'dan 3 más.',
    'Tienes tapas contadas: destapa solo lo necesario.',
  ),
  fiesta(
    'Fiesta sin fin',
    'No tiene final: después de los tableros más grandes siguen llegando '
        'más chiles. Juega hasta quedarte sin corazones.',
    'La fiesta no termina: ¿hasta qué nivel llegas?',
  );

  const GameMode(this.title, this.explain, this.goal);

  final String title;

  /// Explicación corta para el panel de tipos de juego.
  final String explain;

  /// Meta, en una línea, para el encabezado del juego.
  final String goal;

  /// La partida termina al superar el nivel 20 (todos menos la fiesta).
  bool get hasEnd => this != fiesta;

  static GameMode fromName(String? name) =>
      values.firstWhere((m) => m.name == name, orElse: () => clasico);
}

/// Contrarreloj: dificultad extra que se le suma al tablero solo para
/// calcular su tiempo (la presión del reloj también cuenta como
/// dificultad). Es en chiles esperados, la misma unidad del riesgo.
const kTimeExtraDifficulty = 0.2;

/// Contrarreloj: segundos extra al completar una fila o columna.
const kLineBonusSeconds = 3;

/// Tapas contadas: tapas extra al perder un corazón por quedarse sin tapas.
const kExtraLids = 3;

/// Contrarreloj: segundos para resolver el tablero [dealt] de lado [n].
///
/// Sale de lo que midió el revisor: unos segundos por cada olla que tuvo
/// que destapar, más por cada premio que hay que deducir y más por el
/// riesgo (al que se le suman [kTimeExtraDifficulty]). Las dificultades
/// fáciles dan más tiempo: Aprendiz ×1.4, Taquero ×1.2, Cocinero ×1.05 y
/// Maestro ×0.9.
int timeLimitFor(RatedBoard dealt, int n, Difficulty d) {
  final r = dealt.rating;
  final hidden = hiddenPrizeCount(dealt.board, n);
  const factor = [1.4, 1.2, 1.05, 0.9];
  final secs = factor[d.index] *
      (6 + 1.2 * r.opens + 2.5 * hidden + 8 * (r.risk + kTimeExtraDifficulty));
  return max(15, secs.round());
}

/// Tapas contadas: tapas para el tablero [dealt].
///
/// Todos los premios, más la mitad de las demás ollas que destapó el
/// revisor (él abre todo lo seguro, aunque no haga falta), más unas de
/// sobra: Aprendiz 4, Taquero 3, Cocinero 2 y Maestro 1.
int lidsFor(RatedBoard dealt, LevelSpec spec, Difficulty d) {
  final prizes = spec.twos + spec.threes;
  const slack = [4, 3, 2, 1];
  return prizes +
      (max(0, dealt.rating.opens - prizes) * 0.5).ceil() +
      slack[d.index];
}

/// La comanda: (elotes, aguacates) que pide el nivel. Dentro de cada tamaño
/// de tablero pide del 50 % al 90 % de cada uno (al menos uno si hay).
(int, int) orderFor(LevelSpec spec, int level) {
  final p = level > kLastLevel ? 4 : (level - 1) % 5;
  final frac = 0.5 + 0.1 * p;
  int part(int n) => n == 0 ? 0 : max(1, (n * frac).ceil());
  return (part(spec.twos), part(spec.threes));
}
