import 'dart:math';

enum RoundStatus { playing, won, lost, quit }

enum Mark { bomb, one, two, three }

enum Tone { neutral, good, bad }

/// Nombre del ingrediente de cada valor.
String valueName(int v) {
  switch (v) {
    case 0:
      return 'chile';
    case 1:
      return 'frijol';
    case 2:
      return 'elote';
    default:
      return 'aguacate';
  }
}

String markLabel(Mark m) {
  switch (m) {
    case Mark.bomb:
      return 'chile';
    case Mark.one:
      return '1';
    case Mark.two:
      return '2';
    case Mark.three:
      return '3';
  }
}

/// [cantidad de 2, cantidad de 3, bombas] por nivel.
const Map<int, List<List<int>>> kLevels = {
  1: [
    [3, 1, 6],
    [0, 3, 6],
    [5, 0, 6],
    [2, 2, 6],
    [4, 1, 6]
  ],
  2: [
    [1, 3, 7],
    [6, 0, 7],
    [3, 2, 7],
    [0, 4, 7],
    [5, 1, 7]
  ],
  3: [
    [2, 3, 8],
    [7, 0, 8],
    [4, 2, 8],
    [1, 4, 8],
    [6, 1, 8]
  ],
  4: [
    [3, 3, 8],
    [0, 5, 8],
    [8, 0, 10],
    [5, 2, 10],
    [2, 4, 10]
  ],
  5: [
    [7, 1, 10],
    [4, 3, 10],
    [1, 5, 10],
    [9, 0, 10],
    [6, 2, 10]
  ],
  6: [
    [3, 4, 10],
    [0, 6, 10],
    [8, 1, 10],
    [5, 3, 10],
    [2, 5, 10]
  ],
  7: [
    [7, 2, 10],
    [4, 4, 10],
    [1, 6, 13],
    [9, 1, 13],
    [6, 3, 10]
  ],
  8: [
    [0, 7, 10],
    [8, 2, 10],
    [5, 4, 10],
    [2, 6, 10],
    [7, 3, 10]
  ],
};

/// Tablero fijo del tutorial (nivel 0): siempre el mismo, y se puede
/// resolver sin adivinar. 2 elotes, 1 aguacate y 2 chiles.
const kTutorialBoard = [
  1, 1, 1, 1, 1, //
  1, 2, 1, 1, 1, //
  0, 1, 3, 1, 0, //
  1, 1, 1, 1, 2, //
  1, 1, 1, 1, 1, //
];

/// Estado y reglas del juego, sin nada de interfaz.
/// El tablero es una lista de 25 valores: 0 = chile (la "bomba"),
/// 1 = frijol, 2 = elote, 3 = aguacate.
class Game {
  Game({Random? random}) : _rng = random ?? Random();

  final Random _rng;

  int level = 1;
  int total = 0;
  int nextLevel = 1;
  int round = 0;
  int flipped = 0;
  int? hitIndex;
  int roundId = 0;
  RoundStatus status = RoundStatus.playing;
  List<int> board = List.filled(25, 1);
  List<bool> open = List.filled(25, false);
  List<Set<Mark>> memo = List.generate(25, (_) => <Mark>{});

  /// Casillas destapadas al terminar la ronda: índice -> orden de aparición.
  Map<int, int> revealOrder = {};

  /// Líneas que completó el último volteo (0-4 filas, 5-9 columnas).
  /// Una línea está completa cuando todas sus ollas sin chile están
  /// destapadas.
  List<int> justCompleted = [];
  final Set<int> _completed = {};

  String message =
      'Toca una olla para destaparla. Mantenla presionada para anotar.';
  Tone tone = Tone.neutral;

  bool get playing => status == RoundStatus.playing;

  /// El nivel 0 es el tutorial: tablero fijo, un chile no termina la ronda
  /// y su sazón no cuenta para el total.
  bool get tutorial => level == 0;

  /// Nivel al que se va al terminar o saltar el tutorial.
  int afterTutorial = 1;

  /// Empieza el tutorial; al terminarlo se regresa al nivel que se tenía.
  void startTutorial() {
    if (!tutorial) afterTutorial = max(1, shownLevel);
    level = 0;
    newRound();
  }

  /// Sale del tutorial (terminado o saltado) y reparte un tablero normal.
  void endTutorial() {
    level = afterTutorial;
    newRound();
  }

  int get shownLevel => playing ? level : nextLevel;

  void newRound() {
    if (tutorial) {
      _deal(List.of(kTutorialBoard));
      return;
    }
    final configs = kLevels[level]!;
    final cfg = configs[_rng.nextInt(configs.length)];
    final vals = <int>[
      for (var i = 0; i < cfg[0]; i++) 2,
      for (var i = 0; i < cfg[1]; i++) 3,
      for (var i = 0; i < cfg[2]; i++) 0,
    ];
    while (vals.length < 25) {
      vals.add(1);
    }
    vals.shuffle(_rng);
    _deal(vals);
  }

  void _deal(List<int> vals) {
    board = vals;
    open = List.filled(25, false);
    memo = List.generate(25, (_) => <Mark>{});
    revealOrder = {};
    justCompleted = [];
    _completed.clear();
    status = RoundStatus.playing;
    round = 0;
    flipped = 0;
    nextLevel = level;
    hitIndex = null;
    roundId++;
    message = 'Toca una olla para destaparla. Mantenla presionada para anotar.';
    tone = Tone.neutral;
  }

  /// Pasa al nivel que toca y reparte un tablero nuevo.
  void nextRound() {
    level = nextLevel;
    newRound();
  }

  /// Empieza de cero: nivel 1, sazón total en 0 y tablero nuevo.
  void restart() {
    level = 1;
    total = 0;
    newRound();
  }

  /// Hay progreso que se perdería al empezar de cero.
  bool get hasProgress => shownLevel > 1 || total > 0 || round > 0;

  List<int> rowIdx(int r) => List.generate(5, (k) => r * 5 + k);
  List<int> colIdx(int c) => List.generate(5, (k) => k * 5 + c);
  int sumOf(List<int> idx) => idx.fold(0, (s, i) => s + board[i]);
  int bombsOf(List<int> idx) => idx.where((i) => board[i] == 0).length;

  /// Índices de la línea [line]: 0-4 filas, 5-9 columnas.
  List<int> lineIdx(int line) => line < 5 ? rowIdx(line) : colIdx(line - 5);

  /// La línea tiene al menos un ingrediente y todos están destapados.
  /// (Una línea de puros chiles no cuenta: no hay nada que destapar.)
  bool lineComplete(int line) {
    final idx = lineIdx(line);
    return idx.any((k) => board[k] != 0) &&
        idx.every((k) => board[k] == 0 || open[k]);
  }

  /// Voltea una casilla. Devuelve su valor, o null si no se pudo voltear.
  int? flip(int i) {
    if (!playing || open[i]) return null;
    justCompleted = [];
    final v = board[i];
    open[i] = true;
    if (v == 0) {
      hitIndex = i;
      if (tutorial) {
        // En el tutorial el chile solo se muestra: se sigue jugando.
        message = '¡Uy, un chile! Intenta en otro lado.';
        tone = Tone.bad;
        return v;
      }
      _end(RoundStatus.lost);
      return v;
    }
    flipped++;
    for (final line in [i ~/ 5, 5 + i % 5]) {
      if (!_completed.contains(line) && lineComplete(line)) {
        _completed.add(line);
        justCompleted.add(line);
      }
    }
    round = round == 0 ? v : round * v;
    var won = true;
    for (var k = 0; k < 25; k++) {
      if (board[k] >= 2 && !open[k]) {
        won = false;
        break;
      }
    }
    if (won) {
      _end(RoundStatus.won);
    } else {
      message = 'Llevas $round de sazón en esta ronda.';
      tone = Tone.neutral;
    }
    return v;
  }

  /// Pone o quita una marca de nota. Devuelve true si cambió algo.
  bool toggleMemo(int i, Mark m) {
    if (!playing || open[i]) return false;
    final s = memo[i];
    if (!s.remove(m)) s.add(m);
    return true;
  }

  void quit() {
    if (playing && round > 0 && !tutorial) _end(RoundStatus.quit);
  }

  void _end(RoundStatus type) {
    status = type;
    final dropTo = flipped < level ? max(1, flipped) : level;
    switch (type) {
      case RoundStatus.won when tutorial:
        nextLevel = afterTutorial;
        message = '¡Tutorial completado! Ya sabes cocinar.';
        tone = Tone.good;
      case RoundStatus.won:
        total += round;
        nextLevel = min(8, level + 1);
        message = '¡Ronda superada! Ganaste $round de sazón.'
            '${nextLevel > level ? ' Subes al nivel $nextLevel.' : ''}';
        tone = Tone.good;
      case RoundStatus.quit:
        total += round;
        nextLevel = dropTo;
        message = 'Te retiraste con $round de sazón. Así estaban las ollas:';
        tone = Tone.neutral;
      case RoundStatus.lost:
        nextLevel = dropTo;
        message = '¡Enchilado! Te tocó un chile y pierdes el sazón de esta '
            'ronda. Los chiles están marcados en rojo.'
            '${dropTo < level ? ' Bajas al nivel $dropTo.' : ''}';
        round = 0;
        tone = Tone.bad;
      case RoundStatus.playing:
        break;
    }

    // Se destapa todo lo que falta: primero los chiles, luego el resto.
    final hidden = [
      for (var k = 0; k < 25; k++)
        if (!open[k]) k
    ];
    final ordered = [
      ...hidden.where((k) => board[k] == 0),
      ...hidden.where((k) => board[k] != 0),
    ];
    for (var n = 0; n < ordered.length; n++) {
      revealOrder[ordered[n]] = n;
      open[ordered[n]] = true;
    }
  }
}
