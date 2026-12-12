import 'game_logic.dart';

/// Qué hace falta para pasar al siguiente paso del tutorial.
enum TutorialGoal {
  /// Tocar "Siguiente".
  next,

  /// Destapar las ollas de [TutorialStep.need] (todas, o una con `any`).
  open,

  /// Anotar un chile en todas las ollas de [TutorialStep.need].
  markChile,

  /// Ganar la ronda (el jugador busca solo).
  win,

  /// Último paso: el botón lleva al nivel 1.
  finish,
}

/// Dónde va la tarjeta de un mensaje sobre el tablero, para no tapar lo que
/// explica.
enum CardSpot { center, top, bottom }

/// Un paso del tutorial (nivel 0). Las ollas se cuentan de 0 a 24 (fila por
/// 5 más columna) y las pistas de 0 a 9 (0-4 filas, 5-9 columnas).
class TutorialStep {
  const TutorialStep({
    required this.text,
    this.goal = TutorialGoal.next,
    this.need = const {},
    this.any = false,
    this.allow,
    this.ring,
    this.hints = const {},
    this.quit = false,
    this.card = CardSpot.center,
  });

  final String text;
  final TutorialGoal goal;

  /// Ollas que hay que destapar o anotar para avanzar.
  final Set<int> need;

  /// Basta con una de [need].
  final bool any;

  /// Ollas que se pueden tocar en este paso (por omisión, las de [need]).
  final Set<int>? allow;

  /// Ollas resaltadas (por omisión, las de [need]).
  final Set<int>? ring;

  /// Pistas resaltadas.
  final Set<int> hints;

  /// Resalta el botón de retirarse.
  final bool quit;

  /// Posición de la tarjeta en los pasos de mensaje. En los pasos en que hay
  /// que tocar ollas, la tarjeta va arriba del tablero, fuera de él.
  final CardSpot card;

  /// Paso de solo mensaje: mientras se lee, no se puede tocar nada más.
  bool get modal => goal == TutorialGoal.next || goal == TutorialGoal.finish;

  Set<int> get rings => ring ?? need;

  /// Se puede destapar la olla [i].
  bool allowsTap(int i) =>
      goal == TutorialGoal.win ||
      (goal == TutorialGoal.open && (allow ?? need).contains(i));

  /// Se pueden poner notas en la olla [i].
  bool allowsMark(int i) =>
      goal == TutorialGoal.win ||
      (goal == TutorialGoal.markChile && (allow ?? need).contains(i));

  /// Las ollas fuera de juego en este paso se ven atenuadas.
  bool dims(int i) => switch (goal) {
        TutorialGoal.open => !(allow ?? need).contains(i),
        TutorialGoal.markChile => !(allow ?? need).contains(i),
        TutorialGoal.next => ring != null && !ring!.contains(i),
        _ => false,
      };

  bool done(Game g) => switch (goal) {
        TutorialGoal.open =>
          any ? need.any((i) => g.open[i]) : need.every((i) => g.open[i]),
        TutorialGoal.markChile =>
          need.every((i) => g.memo[i].contains(Mark.bomb)),
        TutorialGoal.win => g.status == RoundStatus.won,
        _ => false,
      };
}

Set<int> _row(int r) => {for (var c = 0; c < 5; c++) r * 5 + c};
Set<int> _col(int c) => {for (var r = 0; r < 5; r++) r * 5 + c};

/// Guion del tutorial, sobre [kTutorialBoard].
final kTutorialSteps = <TutorialStep>[
  const TutorialStep(
    text: '¡Bienvenido a la cocina! Bajo cada tapa hay un ingrediente o un '
        'chile muy picante. Tu meta es encontrar todos los elotes y '
        'aguacates sin destapar un chile. Los frijoles no hace falta '
        'destaparlos: puedes dejarlos tapados.',
  ),
  const TutorialStep(
    text: 'Cada ingrediente tiene un valor: frijol 1, elote 2 y aguacate 3. '
        'Al destapar uno, el sazón de la ronda se multiplica por su valor; '
        'por eso el frijol no te da nada.',
  ),
  const TutorialStep(
    text: 'Mira la pista de la fila 1, a la derecha. El número en la olla es '
        'la suma de los ingredientes de la fila y abajo se cuentan sus '
        'chiles. Esta no tiene ninguno: por eso lleva el chile con la señal '
        'de prohibido.',
    hints: {0},
    card: CardSpot.bottom,
  ),
  TutorialStep(
    text: 'Como la fila 1 no tiene chiles, todas sus ollas son seguras. '
        'Toca una para destaparla.',
    goal: TutorialGoal.open,
    need: _row(0),
    any: true,
    hints: const {0},
  ),
  const TutorialStep(
    text: '¡Un frijol! La fila 1 suma 5 y tiene 5 ollas: son puros frijoles. '
        'Aquí no hay premio; mejor busca en otro lado.',
    hints: {0},
    card: CardSpot.bottom,
  ),
  TutorialStep(
    text: 'Ahora la columna 3, abajo: no tiene chiles y suma 7, más que sus '
        '5 ollas. Ahí se esconde algo bueno. Destápala completa.',
    goal: TutorialGoal.open,
    need: _col(2),
    hints: const {7},
  ),
  const TutorialStep(
    text: 'La fila 3 tiene 2 chiles. Las columnas 2 y 4 no tienen ninguno, '
        'así que los chiles solo pueden estar en las orillas de la fila.',
    ring: {10, 14},
    hints: {2, 6, 8},
    card: CardSpot.top,
  ),
  const TutorialStep(
    text: 'Anótalo: mantén presionada cada olla de la orilla y elige el chile '
        'en el menú.',
    goal: TutorialGoal.markChile,
    need: {10, 14},
    hints: {2},
  ),
  const TutorialStep(
    text: 'Las otras dos ollas de la fila 3 son seguras. Destápalas para '
        'completar la fila.',
    goal: TutorialGoal.open,
    need: {11, 13},
    hints: {2},
  ),
  TutorialStep(
    text: 'La fila 2 y la columna 2 suman 6 y no tienen chiles: cada una '
        'esconde un elote. Destapa la olla donde se cruzan.',
    goal: TutorialGoal.open,
    need: const {6},
    allow: {..._row(1), ..._col(1)},
    ring: const {},
    hints: const {1, 6},
  ),
  const TutorialStep(
    text: 'Si no estás seguro de dónde seguir, puedes retirarte con el sazón '
        'que llevas. Si destapas un chile, pierdes el sazón de la ronda. '
        'Aquí estás practicando: un chile no te hace perder.',
    quit: true,
  ),
  const TutorialStep(
    text: 'Te falta un elote. Ahora te toca a ti: usa las pistas para '
        'encontrarlo.',
    goal: TutorialGoal.win,
  ),
  const TutorialStep(
    text: '¡Lo lograste! Ya sabes cocinar. Desde el nivel 1 los tableros '
        'cambian cada vez. En el engrane puedes cambiar la música y el fondo, '
        'ajustar el volumen y repasar "Cómo se juega".',
    goal: TutorialGoal.finish,
  ),
];
