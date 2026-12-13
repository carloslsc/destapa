import 'dart:math';

import 'difficulty.dart';
import 'modes.dart';

export 'difficulty.dart';
export 'modes.dart';

enum RoundStatus { playing, won, lost }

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

/// Tablero fijo del tutorial (nivel 0): siempre el mismo, y se puede
/// resolver sin adivinar. 2 elotes, 1 aguacate y 2 chiles.
const kTutorialBoard = [
  1, 1, 1, 1, 1, //
  1, 2, 1, 1, 1, //
  0, 1, 3, 1, 0, //
  1, 1, 1, 1, 2, //
  1, 1, 1, 1, 1, //
];

/// Separa los miles con comas: 1234567 -> "1,234,567".
String formatScore(int v) {
  final digits = v.abs().toString();
  final out = StringBuffer(v < 0 ? '-' : '');
  for (var k = 0; k < digits.length; k++) {
    if (k > 0 && (digits.length - k) % 3 == 0) out.write(',');
    out.write(digits[k]);
  }
  return out.toString();
}

/// Nivel de calor (1 a 8) para el fondo "El picor del nivel", que se
/// calienta a lo largo de la partida.
int heatLevel(int level) =>
    (1 + (level.clamp(1, kLastLevel) - 1) * 7 / (kLastLevel - 1)).round();

/// Lo que costó un corazón sin destapar un chile: se acabó el tiempo
/// (contrarreloj) o las tapas (tapas contadas).
enum Penalty { time, lids }

/// Estado y reglas del juego, sin nada de interfaz.
///
/// Una partida tiene [kLastLevel] niveles; el tablero crece de 4×4 a 7×7 (ver
/// `difficulty.dart`). El tablero es una lista de [size] × [size] valores:
/// 0 = chile, 1 = frijol, 2 = elote, 3 = aguacate.
///
/// Cada corazón aguanta un chile: al destaparlo se pierde el corazón y se
/// sigue en el mismo tablero. Un chile sin corazones termina la partida.
class Game {
  Game(
      {Random? random,
      this.difficulty = Difficulty.aprendiz,
      this.mode = GameMode.clasico})
      : _rng = random ?? Random(),
        hearts = difficulty.startHearts,
        heartSlots = difficulty.startHearts;

  final Random _rng;

  Difficulty difficulty;
  GameMode mode;
  int level = 1;
  int total = 0;
  int hearts;

  /// Ranuras de corazón ganadas en la partida (los perdidos quedan como
  /// ranuras vacías): el máximo de corazones que se ha tenido.
  int heartSlots;
  int nextLevel = 1;
  int round = 0;
  int flipped = 0;

  /// Lado del tablero en curso.
  int size = 5;

  /// Último chile destapado, y todos los de esta ronda.
  int? hitIndex;
  final Set<int> hits = {};

  /// Corazones ganados al superar el nivel.
  int heartsGained = 0;

  /// Contrarreloj: segundos del nivel y los que quedan.
  int timeLimit = 0;
  double timeLeft = 0;

  /// Tapas contadas: tapas del tablero y las que quedan.
  int lids = 0;
  int lidsLeft = 0;

  /// La comanda: (elotes, aguacates) que pide el nivel.
  (int, int) order = (0, 0);

  /// Sazón extra del último nivel superado (por tiempo o tapas sobrantes).
  int bonus = 0;

  /// Lo que costó un corazón en la última jugada, si no fue un chile.
  Penalty? penalty;

  /// El reloj corre en este nivel.
  bool get timed => mode == GameMode.contrarreloj && !tutorial;

  /// Las tapas se cuentan en este nivel.
  bool get counted => mode == GameMode.tapas && !tutorial;

  /// El nivel se gana con una comanda.
  bool get ordered => mode == GameMode.comanda && !tutorial;

  /// Elotes y aguacates destapados en la ronda.
  int openedOf(int value) {
    var k = 0;
    for (var i = 0; i < board.length; i++) {
      if (open[i] && board[i] == value && !revealOrder.containsKey(i)) k++;
    }
    return k;
  }

  int roundId = 0;
  RoundStatus status = RoundStatus.playing;
  List<int> board = List.filled(25, 1);
  List<bool> open = List.filled(25, false);
  List<Set<Mark>> memo = List.generate(25, (_) => <Mark>{});

  /// Casillas destapadas al terminar la ronda: índice -> orden de aparición.
  Map<int, int> revealOrder = {};

  /// Líneas que completó el último volteo (filas 0 a size-1, columnas
  /// size a 2·size-1). Una línea está completa cuando todas sus ollas sin
  /// chile están destapadas.
  List<int> justCompleted = [];
  final Set<int> _completed = {};

  String message =
      'Toca una olla para destaparla. Mantenla presionada para anotar.';
  Tone tone = Tone.neutral;

  bool get playing => status == RoundStatus.playing;

  /// Se superó el último nivel: la partida está completa (la fiesta sin fin
  /// no termina).
  bool get finished =>
      status == RoundStatus.won &&
      !tutorial &&
      mode.hasEnd &&
      level >= kLastLevel;

  /// La partida terminó (sin corazones o completa).
  bool get runOver => !tutorial && (status == RoundStatus.lost || finished);

  /// El nivel 0 es el tutorial: tablero fijo de 5×5, un chile no quita
  /// corazones y su sazón no cuenta para el total.
  bool get tutorial => level == 0;

  /// Nivel al que se va al terminar o saltar el tutorial.
  int afterTutorial = 1;

  /// Partida en curso antes de entrar al tutorial, para regresar a ella.
  Map<String, Object?>? _beforeTutorial;

  /// Empieza el tutorial; al terminarlo se regresa a la partida que se
  /// tenía, con el mismo tablero.
  void startTutorial() {
    if (!tutorial) {
      afterTutorial = max(1, shownLevel);
      _beforeTutorial = playing ? toJson() : null;
    }
    level = 0;
    newRound();
  }

  /// Sale del tutorial (terminado o saltado) y regresa a la partida.
  void endTutorial() {
    final saved = _beforeTutorial;
    _beforeTutorial = null;
    if (saved != null && restore(saved)) return;
    level = afterTutorial;
    newRound();
  }

  int get shownLevel => playing || runOver ? level : nextLevel;

  void newRound() {
    if (tutorial) {
      _deal(List.of(kTutorialBoard), 5);
      return;
    }
    final spec = specFor(level, difficulty.rules);
    final dealt = dealRated(level, difficulty.rules, _rng);
    _deal(dealt.board, spec.size);
    _setupMode(dealt, spec);
  }

  /// Tiempo, tapas y comanda del tablero recién repartido.
  void _setupMode(RatedBoard dealt, LevelSpec spec) {
    timeLimit = timeLimitFor(dealt, spec.size, difficulty);
    timeLeft = timeLimit.toDouble();
    lids = lidsFor(dealt, spec, difficulty);
    lidsLeft = lids;
    order = orderFor(spec, level);
  }

  void _deal(List<int> vals, int n) {
    size = n;
    board = vals;
    open = List.filled(n * n, false);
    memo = List.generate(n * n, (_) => <Mark>{});
    revealOrder = {};
    justCompleted = [];
    _completed.clear();
    hits.clear();
    status = RoundStatus.playing;
    round = 0;
    flipped = 0;
    heartsGained = 0;
    bonus = 0;
    penalty = null;
    nextLevel = level;
    hitIndex = null;
    roundId++;
    message = 'Toca una olla para destaparla. Mantenla presionada para anotar.';
    tone = Tone.neutral;
  }

  /// Sigue después de la ronda: al siguiente nivel, o a una partida nueva
  /// si la anterior ya terminó.
  void nextRound() {
    if (runOver) {
      restart();
      return;
    }
    level = nextLevel;
    newRound();
  }

  /// Partida nueva: nivel 1, sazón total en 0 y los corazones iniciales de
  /// la dificultad.
  void restart() {
    level = 1;
    total = 0;
    hearts = difficulty.startHearts;
    heartSlots = hearts;
    newRound();
  }

  /// Hay progreso que se perdería al empezar de cero.
  bool get hasProgress => shownLevel > 1 || total > 0 || round > 0;

  List<int> rowIdx(int r) => List.generate(size, (k) => r * size + k);
  List<int> colIdx(int c) => List.generate(size, (k) => k * size + c);
  int sumOf(List<int> idx) => idx.fold(0, (s, i) => s + board[i]);
  int bombsOf(List<int> idx) => idx.where((i) => board[i] == 0).length;

  /// Índices de la línea [line]: filas 0 a size-1, columnas después.
  List<int> lineIdx(int line) =>
      line < size ? rowIdx(line) : colIdx(line - size);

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
    penalty = null;
    final v = board[i];
    open[i] = true;
    if (counted) lidsLeft--;
    if (v == 0) {
      hitIndex = i;
      hits.add(i);
      if (tutorial) {
        // En el tutorial el chile solo se muestra: se sigue jugando.
        message = '¡Uy, un chile! Intenta en otro lado.';
        tone = Tone.bad;
        return v;
      }
      if (hearts > 0) {
        hearts--;
        message = hearts == 0
            ? '¡Enchilado! Perdiste tu último corazón: el próximo chile '
                'termina la partida.'
            : '¡Enchilado! Pierdes un corazón; te quedan $hearts.';
        tone = Tone.bad;
        _checkLids();
        return v;
      }
      _end(RoundStatus.lost);
      return v;
    }
    flipped++;
    for (final line in [i ~/ size, size + i % size]) {
      if (!_completed.contains(line) && lineComplete(line)) {
        _completed.add(line);
        justCompleted.add(line);
      }
    }
    if (timed) timeLeft += kLineBonusSeconds * justCompleted.length;
    round = round == 0 ? v : round * v;
    if (_goalMet()) {
      _end(RoundStatus.won);
    } else {
      message = 'Llevas ${formatScore(round)} de sazón en esta ronda.';
      tone = Tone.neutral;
      _checkLids();
    }
    return v;
  }

  /// Ya se cumplió la meta del nivel: la comanda, o todos los premios.
  bool _goalMet() {
    if (ordered) {
      return openedOf(2) >= order.$1 && openedOf(3) >= order.$2;
    }
    for (var k = 0; k < board.length; k++) {
      if (board[k] >= 2 && !open[k]) return false;
    }
    return true;
  }

  /// Tapas contadas: sin tapas y con premios por destapar cuesta un corazón.
  void _checkLids() {
    if (counted && playing && lidsLeft <= 0) _penalize(Penalty.lids);
  }

  /// Contrarreloj: avanza el reloj [dt] segundos. Si se acaba el tiempo
  /// cuesta un corazón (o la partida).
  void tick(double dt) {
    if (!timed || !playing) return;
    penalty = null;
    timeLeft -= dt;
    if (timeLeft <= 0) {
      timeLeft = 0;
      _penalize(Penalty.time);
    }
  }

  /// Quita un corazón por [kind] y da más tiempo o tapas; sin corazones,
  /// termina la partida.
  void _penalize(Penalty kind) {
    penalty = kind;
    if (hearts <= 0) {
      _end(RoundStatus.lost);
      return;
    }
    hearts--;
    switch (kind) {
      case Penalty.time:
        timeLeft = max(10, timeLimit * 0.5).roundToDouble();
        message = '¡Se acabó el tiempo! Pierdes un corazón y tienes '
            '${timeLeft.round()} segundos más.';
      case Penalty.lids:
        lidsLeft += kExtraLids;
        message = '¡Sin tapas! Pierdes un corazón y te dan $kExtraLids '
            'tapas más.';
    }
    tone = Tone.bad;
  }

  /// Pone o quita una marca de nota. Devuelve true si cambió algo.
  bool toggleMemo(int i, Mark m) {
    if (!playing || open[i]) return false;
    final s = memo[i];
    if (!s.remove(m)) s.add(m);
    return true;
  }

  void _end(RoundStatus type) {
    status = type;
    switch (type) {
      case RoundStatus.won when tutorial:
        nextLevel = afterTutorial;
        message = '¡Tutorial completado! Ya sabes cocinar.';
        tone = Tone.good;
      case RoundStatus.won when mode.hasEnd && level >= kLastLevel:
        bonus = _bonus();
        total += round + bonus;
        nextLevel = level;
        message = '¡Partida completa! Terminaste con ${formatScore(total)} '
            'de sazón.';
        tone = Tone.good;
      case RoundStatus.won:
        bonus = _bonus();
        total += round + bonus;
        nextLevel = level + 1;
        heartsGained = min(difficulty.heartsFor(level), kMaxHearts - hearts);
        hearts += heartsGained;
        heartSlots = max(heartSlots, hearts);
        message = '¡Nivel superado! Ganaste ${formatScore(round + bonus)} de '
            'sazón${bonus > 0 ? ' (${formatScore(bonus)} de premio)' : ''}.'
            '${heartsGained > 0 ? ' ¡Y un corazón!' : ''}';
        tone = Tone.good;
      case RoundStatus.lost:
        nextLevel = level;
        final why = switch (penalty) {
          Penalty.time => 'Se acabó el tiempo y no',
          Penalty.lids => 'Se acabaron las tapas y no',
          null => 'No',
        };
        message = '¡$why te quedan corazones! La partida termina en el '
            'nivel $level con ${formatScore(total)} de sazón.';
        round = 0;
        tone = Tone.bad;
      case RoundStatus.playing:
        break;
    }

    // Se destapa todo lo que falta: primero los chiles, luego el resto.
    final hidden = [
      for (var k = 0; k < board.length; k++)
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

  /// Premio al superar el nivel: el tiempo o las tapas que sobraron, por el
  /// número de nivel.
  int _bonus() {
    if (timed) return timeLeft.floor() * level;
    if (counted) return max(0, lidsLeft) * level * 2;
    return 0;
  }

  /// La partida para guardarla. A media ronda incluye el tablero, para que
  /// al volver siga igual (y no se pueda cambiar de tablero saliendo).
  Map<String, Object?> toJson() => {
        'level': playing ? level : nextLevel,
        'total': total,
        'hearts': hearts,
        'slots': heartSlots,
        'mode': mode.name,
        if (playing && !tutorial) ...{
          'timeLimit': timeLimit,
          'timeLeft': timeLeft,
          'lids': lids,
          'lidsLeft': lidsLeft,
          'order': [order.$1, order.$2],
          'size': size,
          'board': board,
          'open': [
            for (var i = 0; i < open.length; i++)
              if (open[i]) i
          ],
          'hits': hits.toList(),
          'round': round,
          'flipped': flipped,
        },
      };

  /// Retoma una partida guardada con [toJson]. Devuelve false si los datos
  /// no sirven (y no cambia nada).
  bool restore(Map<String, Object?> json) {
    try {
      final lv = (json['level'] as num).toInt();
      if (lv < 1 || lv > (mode.hasEnd ? kLastLevel : 9999)) return false;
      final t = (json['total'] as num).toInt();
      final h = (json['hearts'] as num).toInt().clamp(0, kMaxHearts);
      final b =
          (json['board'] as List?)?.map((e) => (e as num).toInt()).toList();
      final n = (json['size'] as num?)?.toInt();
      level = lv;
      total = t;
      hearts = h;
      heartSlots =
          max(h, ((json['slots'] as num?)?.toInt() ?? h)).clamp(0, kMaxHearts);
      if (b == null ||
          n == null ||
          n != boardSizeFor(lv) ||
          b.length != n * n) {
        newRound();
        return true;
      }
      _deal(b, n);
      final spec = specFor(lv, difficulty.rules);
      _setupMode((board: b, rating: rateBoard(b, n)), spec);
      timeLimit = (json['timeLimit'] as num?)?.toInt() ?? timeLimit;
      timeLeft = (json['timeLeft'] as num?)?.toDouble() ?? timeLeft;
      lids = (json['lids'] as num?)?.toInt() ?? lids;
      lidsLeft = (json['lidsLeft'] as num?)?.toInt() ?? lidsLeft;
      if (json['order'] case [final num a, final num b]) {
        order = (a.toInt(), b.toInt());
      }
      for (final i in (json['open'] as List? ?? const [])) {
        open[(i as num).toInt()] = true;
      }
      for (final i in (json['hits'] as List? ?? const [])) {
        hits.add((i as num).toInt());
      }
      hitIndex = hits.isEmpty ? null : hits.last;
      round = (json['round'] as num?)?.toInt() ?? 0;
      flipped = (json['flipped'] as num?)?.toInt() ?? 0;
      for (var line = 0; line < 2 * n; line++) {
        if (lineComplete(line)) _completed.add(line);
      }
      if (round > 0) {
        message = 'Llevas ${formatScore(round)} de sazón en esta ronda.';
      }
      return true;
    } catch (_) {
      return false;
    }
  }
}
