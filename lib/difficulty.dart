import 'dart:math';

/// Dificultad de Destapa: 20 niveles, tableros de 4×4 a 7×7, corazones y
/// un revisor que mide cada tablero antes de repartirlo.
///
/// Sin dependencias de Flutter: `tool/calibrate.dart` lo usa para simular
/// miles de partidas y medir qué tan difícil es cada modo.

/// Último nivel: al superarlo se completa la partida.
const kLastLevel = 20;

/// Máximo de corazones.
const kMaxHearts = 5;

/// Lado del tablero de cada nivel: 4×4 del 1 al 5, 5×5 del 6 al 10, 6×6 del
/// 11 al 15 y 7×7 del 16 al 20.
int boardSizeFor(int level) => 4 + ((level.clamp(1, kLastLevel) - 1) ~/ 5);

/// Reglas de una dificultad (ver [Difficulty]).
class Rules {
  const Rules({
    required this.startHearts,
    required this.heartEvery,
    required this.levels,
  });

  /// Corazones al empezar la partida.
  final int startHearts;

  /// Se gana un corazón al superar cada tantos niveles (hasta [kMaxHearts]).
  final int heartEvery;

  /// (chiles, premios) de cada nivel, del 1 al 20. Los premios son elotes y
  /// aguacates; el resto del tablero son frijoles. En cada tamaño de tablero
  /// cada nivel trae más chiles, más premios o ambos que el anterior.
  final List<(int, int)> levels;

  /// Corazones que se ganan al superar [level].
  int heartsFor(int level) => level % heartEvery == 0 ? 1 : 0;
}

enum Difficulty {
  aprendiz(
    'Aprendiz del barrio',
    'Para empezar con calma.',
    Rules(startHearts: 2, heartEvery: 3, levels: [
      (2, 3), (3, 3), (4, 4), (5, 4), (6, 5), // 4×4
      (4, 5), (5, 6), (6, 6), (7, 6), (8, 6), // 5×5
      (6, 7), (7, 7), (8, 8), (9, 8), (10, 8), // 6×6
      (9, 10), (10, 10), (11, 11), (11, 12), (12, 12), // 7×7
    ]),
  ),
  taquero(
    'Taquero de esquina',
    'Ya le sabes al comal.',
    Rules(startHearts: 1, heartEvery: 3, levels: [
      (3, 3), (4, 3), (5, 4), (6, 4), (7, 5), //
      (5, 5), (6, 6), (7, 6), (8, 6), (9, 6), //
      (7, 7), (8, 7), (9, 8), (10, 8), (11, 8), //
      (10, 10), (11, 10), (12, 11), (13, 11), (13, 12), //
    ]),
  ),
  cocinero(
    'Cocinero de fonda',
    'Más chiles y menos ayudas.',
    Rules(startHearts: 1, heartEvery: 4, levels: [
      (3, 4), (4, 4), (5, 5), (6, 5), (7, 5), //
      (5, 5), (6, 6), (7, 6), (8, 7), (9, 7), //
      (7, 8), (8, 8), (9, 9), (10, 9), (11, 9), //
      (11, 11), (12, 11), (12, 12), (13, 12), (14, 12), //
    ]),
  ),
  maestro(
    'Maestro del sazón',
    'Solo para valientes.',
    Rules(startHearts: 0, heartEvery: 4, levels: [
      (4, 4), (5, 4), (5, 5), (6, 5), (7, 5), //
      (6, 6), (7, 6), (8, 6), (8, 7), (9, 7), //
      (8, 8), (9, 8), (10, 9), (11, 9), (12, 9), //
      (11, 11), (12, 11), (13, 12), (14, 12), (15, 12), //
    ]),
  );

  const Difficulty(this.title, this.blurb, this.rules);

  final String title;

  /// Nombre corto ("Aprendiz", "Taquero"...).
  String get short => title.split(' ').first;
  final String blurb;
  final Rules rules;

  int get startHearts => rules.startHearts;
  int get heartEvery => rules.heartEvery;
  int heartsFor(int level) => rules.heartsFor(level);

  static Difficulty fromName(String? name) =>
      values.firstWhere((d) => d.name == name, orElse: () => taquero);
}

/// Contenido de un tablero: lado, chiles, elotes (2) y aguacates (3). Los
/// demás son frijoles (1).
class LevelSpec {
  const LevelSpec(this.size, this.chiles, this.twos, this.threes);

  final int size;
  final int chiles, twos, threes;

  int get cells => size * size;

  @override
  String toString() =>
      '${size}x$size: $chiles chiles, $twos elotes, $threes aguacates';
}

/// Contenido del tablero de [level]: los chiles y premios de la tabla de
/// la dificultad; de los premios, del 30 % al 45 % son aguacates (más en
/// niveles altos).
///
/// Después del nivel 20 (solo en "Fiesta sin fin") sigue en 7×7: un chile
/// más por nivel y un premio más cada 3 niveles, hasta que solo quedan 8
/// frijoles; de ahí en adelante se mantiene.
LevelSpec specFor(int level, Rules d) {
  if (level > kLastLevel) {
    final extra = level - kLastLevel;
    final (c0, k0) = d.levels.last;
    final prizes = min(k0 + extra ~/ 3, 16);
    final chiles = min(c0 + extra, 49 - prizes - 8);
    final threes = max(1, (prizes * 0.45).round());
    return LevelSpec(7, chiles, prizes - threes, threes);
  }
  final l = level.clamp(1, kLastLevel);
  final x = (l - 1) / (kLastLevel - 1);
  final n = boardSizeFor(l);
  final (chiles, prizes) = d.levels[l - 1];
  final threes = max(1, (prizes * (0.30 + 0.15 * x)).round());
  return LevelSpec(n, chiles, prizes - threes, threes);
}

/// Medición de un tablero hecha por el revisor.
class BoardRating {
  const BoardRating(this.risk, this.guesses, this.hits, [this.opens = 0]);

  /// Chiles que esperaría destapar un jugador cuidadoso: la suma de la
  /// probabilidad de chile de cada olla que tuvo que adivinar.
  final double risk;

  /// Veces que tuvo que adivinar (sin ninguna olla segura a la vista).
  final int guesses;

  /// Chiles que destapó en esta simulación.
  final int hits;

  /// Ollas que destapó (seguras y adivinadas): el trabajo del tablero.
  final int opens;
}

/// Tablero repartido junto con su medición.
typedef RatedBoard = ({List<int> board, BoardRating rating});

/// Reparte un tablero al azar para [level]: prueba 7, los mide con el
/// revisor y se queda con el tercero de menor riesgo. Así se descartan los
/// que más dependen de la suerte y cada nivel se siente parejo.
RatedBoard dealRated(int level, Rules rules, Random rng) {
  final spec = specFor(level, rules);
  final rated = [
    for (var k = 0; k < 7; k++)
      (() {
        final b = randomBoard(spec, rng);
        return (board: b, rating: rateBoard(b, spec.size));
      })(),
  ]..sort((a, b) => a.rating.risk.compareTo(b.rating.risk));
  return rated[2];
}

/// Como [dealRated], solo el tablero.
List<int> dealBoard(int level, Rules rules, Random rng) =>
    dealRated(level, rules, rng).board;

/// Premios en ollas cuya fila y columna tienen chiles (los que hay que
/// deducir: no salen abriendo solo las líneas sin chiles).
int hiddenPrizeCount(List<int> board, int n) {
  final rowChile = List.filled(n, false), colChile = List.filled(n, false);
  for (var i = 0; i < n * n; i++) {
    if (board[i] == 0) {
      rowChile[i ~/ n] = true;
      colChile[i % n] = true;
    }
  }
  var k = 0;
  for (var i = 0; i < n * n; i++) {
    if (board[i] >= 2 && rowChile[i ~/ n] && colChile[i % n]) k++;
  }
  return k;
}

/// Tablero al azar con el contenido de [spec] que cumple la regla de
/// [hasHiddenPrize].
List<int> randomBoard(LevelSpec spec, Random rng) {
  final vals = <int>[
    for (var i = 0; i < spec.chiles; i++) 0,
    for (var i = 0; i < spec.twos; i++) 2,
    for (var i = 0; i < spec.threes; i++) 3,
  ];
  while (vals.length < spec.cells) {
    vals.add(1);
  }
  for (var k = 0; k < 500; k++) {
    vals.shuffle(rng);
    if (hasHiddenPrize(vals, spec.size)) break;
  }
  return vals;
}

/// Regla de todos los tableros: al menos un elote o aguacate está en una
/// olla cuya fila y cuya columna tienen chiles. Así ningún tablero se
/// resuelve abriendo solo las filas y columnas sin chiles (las verdes).
bool hasHiddenPrize(List<int> board, int n) => hiddenPrizeCount(board, n) > 0;

/// El revisor: juega [board] como un jugador cuidadoso que solo ve las
/// pistas. Destapa toda olla que sabe segura; si no hay, adivina la olla
/// que podría tener premio con menos probabilidad de chile. Termina al
/// destapar todos los elotes y aguacates.
///
/// Con [order] ("La comanda") termina al conseguir esos elotes y aguacates.
BoardRating rateBoard(List<int> board, int n, {(int, int)? order}) {
  final s = _Solver(board, n, order);
  return s.play();
}

class _Solver {
  _Solver(this.board, this.n, this.order)
      : masks = List.filled(n * n, 15),
        opened = List.filled(n * n, false),
        pRow = List.filled(n * n, 0),
        pCol = List.filled(n * n, 0) {
    for (var line = 0; line < 2 * n; line++) {
      final idx = _idx(line);
      sums.add(idx.fold(0, (a, i) => a + board[i]));
      bombs.add(idx.where((i) => board[i] == 0).length);
    }
  }

  final List<int> board;
  final int n;

  /// Elotes y aguacates que pide la comanda (null: todos).
  final (int, int)? order;
  var opens = 0;

  /// Valores posibles de cada olla (bit v = puede valer v).
  final List<int> masks;
  final List<bool> opened;
  final sums = <int>[];
  final bombs = <int>[];

  /// Probabilidad de chile según la fila y según la columna.
  final List<double> pRow, pCol;

  List<int> _idx(int line) => line < n
      ? [for (var c = 0; c < n; c++) line * n + c]
      : [for (var r = 0; r < n; r++) r * n + (line - n)];

  BoardRating play() {
    var risk = 0.0;
    var guesses = 0;
    var hits = 0;
    while (true) {
      _propagate();
      var progress = false;
      for (var i = 0; i < n * n; i++) {
        if (!opened[i] && masks[i] & 1 == 0) {
          _open(i);
          progress = true;
        }
      }
      if (progress) continue;
      if (_won()) break;

      // Adivinar: la olla con posible premio y menos riesgo.
      var unknownCells = 0, unknownBombs = 0;
      for (var i = 0; i < n * n; i++) {
        if (!opened[i]) {
          unknownCells++;
          if (board[i] == 0) unknownBombs++;
        }
      }
      // La probabilidad base usa lo que el jugador puede saber: los chiles
      // que faltan según las pistas (todos los chiles siguen tapados).
      final q = (unknownBombs / max(1, unknownCells)).clamp(0.01, 0.99);
      var best = -1;
      var bestP = 2.0;
      for (var i = 0; i < n * n; i++) {
        if (opened[i] || masks[i] & 12 == 0) continue;
        final p = _combine(pRow[i], pCol[i], q);
        if (p < bestP) {
          bestP = p;
          best = i;
        }
      }
      if (best < 0) break; // no debería pasar
      risk += bestP;
      guesses++;
      if (board[best] == 0) hits++;
      _open(best);
    }
    return BoardRating(risk, guesses, hits, opens);
  }

  bool _won() {
    if (order case (final twos, final threes)) {
      var t = 0, th = 0;
      for (var i = 0; i < n * n; i++) {
        if (!opened[i]) continue;
        if (board[i] == 2) t++;
        if (board[i] == 3) th++;
      }
      return t >= twos && th >= threes;
    }
    for (var i = 0; i < n * n; i++) {
      if (board[i] >= 2 && !opened[i]) return false;
    }
    return true;
  }

  void _open(int i) {
    opens++;
    opened[i] = true;
    masks[i] = 1 << board[i];
  }

  /// Junta las dos estimaciones (fila y columna). La mitad es el promedio
  /// y la mitad las toma como evidencias independientes sobre la
  /// probabilidad base [q]: el promedio sobreestima el riesgo y la otra lo
  /// subestima; juntas coinciden con los chiles que de verdad se destapan
  /// (ver `tool/calibrate.dart`).
  static double _combine(double a, double b, double q) {
    final yes = a * b / q;
    final no = (1 - a) * (1 - b) / (1 - q);
    final bayes = yes + no <= 0 ? max(a, b) : yes / (yes + no);
    return (bayes + (a + b) / 2) / 2;
  }

  /// Reduce los valores posibles línea por línea hasta que ya no cambian.
  void _propagate() {
    var changed = true;
    while (changed) {
      changed = false;
      for (var line = 0; line < 2 * n; line++) {
        if (_line(line)) changed = true;
      }
    }
  }

  /// Cuenta todas las formas de llenar la línea que cumplen su suma y sus
  /// chiles (programación dinámica). Quita los valores imposibles de cada
  /// olla y guarda la probabilidad de chile. Devuelve si cambió algo.
  bool _line(int line) {
    final idx = _idx(line);
    final sumT = sums[line], bombT = bombs[line];
    final sw = sumT + 1, bw = bombT + 1;
    int at(int s, int b) => s * bw + b;
    // f[k]: formas de llenar las primeras k ollas; g[k]: las demás.
    final f = List.generate(n + 1, (_) => List<double>.filled(sw * bw, 0));
    final g = List.generate(n + 1, (_) => List<double>.filled(sw * bw, 0));
    f[0][at(0, 0)] = 1;
    for (var k = 0; k < n; k++) {
      final m = masks[idx[k]];
      final from = f[k], to = f[k + 1];
      for (var s = 0; s <= sumT; s++) {
        for (var b = 0; b <= bombT; b++) {
          final w = from[at(s, b)];
          if (w == 0) continue;
          for (var v = 0; v < 4; v++) {
            if (m & (1 << v) == 0) continue;
            final s2 = s + v, b2 = b + (v == 0 ? 1 : 0);
            if (s2 <= sumT && b2 <= bombT) to[at(s2, b2)] += w;
          }
        }
      }
    }
    final total = f[n][at(sumT, bombT)];
    if (total == 0) return false; // no debería pasar con un tablero real
    g[n][at(sumT, bombT)] = 1;
    for (var k = n - 1; k >= 0; k--) {
      final m = masks[idx[k]];
      final next = g[k + 1], cur = g[k];
      for (var s = 0; s <= sumT; s++) {
        for (var b = 0; b <= bombT; b++) {
          var w = 0.0;
          for (var v = 0; v < 4; v++) {
            if (m & (1 << v) == 0) continue;
            final s2 = s + v, b2 = b + (v == 0 ? 1 : 0);
            if (s2 <= sumT && b2 <= bombT) w += next[at(s2, b2)];
          }
          cur[at(s, b)] = w;
        }
      }
    }
    var changed = false;
    for (var k = 0; k < n; k++) {
      final i = idx[k];
      final m = masks[i];
      var newMask = 0;
      var zero = 0.0;
      for (var v = 0; v < 4; v++) {
        if (m & (1 << v) == 0) continue;
        var c = 0.0;
        for (var s = 0; s <= sumT; s++) {
          for (var b = 0; b <= bombT; b++) {
            final w = f[k][at(s, b)];
            if (w == 0) continue;
            final s2 = s + v, b2 = b + (v == 0 ? 1 : 0);
            if (s2 <= sumT && b2 <= bombT) c += w * g[k + 1][at(s2, b2)];
          }
        }
        if (c > 0) newMask |= 1 << v;
        if (v == 0) zero = c;
      }
      if (newMask != m) {
        masks[i] = newMask;
        changed = true;
      }
      final p = zero / total;
      if (line < n) {
        pRow[i] = p;
      } else {
        pCol[i] = p;
      }
    }
    return changed;
  }
}
