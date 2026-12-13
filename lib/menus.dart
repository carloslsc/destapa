import 'package:flutter/material.dart';

import 'audio.dart';
import 'game_logic.dart';
import 'scores.dart';
import 'palette.dart';
import 'settings.dart';
import 'widgets/backgrounds.dart';
import 'widgets/game_ui.dart';
import 'fonts.dart';

/// Paneles que se abren desde el menú principal y desde la pausa.

/// Controles de audio: volúmenes, silencio y tema de música. Cada cambio se
/// aplica al momento y se guarda.
class AudioSettings extends StatefulWidget {
  const AudioSettings({super.key});

  @override
  State<AudioSettings> createState() => _AudioSettingsState();
}

class _AudioSettingsState extends State<AudioSettings> {
  final audio = GameAudio.shared;

  void _step(int by) {
    const all = MusicTrack.values;
    final t = all[(all.indexOf(audio.track) + by) % all.length];
    setState(() => audio.setTrack(t));
    Prefs.save(Prefs.musicTrack, t.name);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PanelWell(
          child: Column(
            children: [
              GameSlider(
                name: 'Música',
                icon: Icons.music_note_rounded,
                value: audio.musicVolume,
                onChanged: (v) => setState(() => audio.setMusicVolume(v)),
                onChangeEnd: (v) => Prefs.save(Prefs.musicVolume, v),
              ),
              const SizedBox(height: 6),
              GameSlider(
                name: 'Efectos',
                icon: Icons.graphic_eq_rounded,
                value: audio.sfxVolume,
                onChanged: (v) => setState(() => audio.setSfxVolume(v)),
                onChangeEnd: (v) {
                  audio.play(Sfx.elote); // se escucha cómo quedó
                  Prefs.save(Prefs.sfxVolume, v);
                },
              ),
              const SizedBox(height: 10),
              GameToggle(
                label: 'Silenciar todo',
                icon: audio.muted
                    ? Icons.volume_off_rounded
                    : Icons.volume_up_rounded,
                value: audio.muted,
                onChanged: (m) {
                  setState(() => audio.setMuted(m));
                  Prefs.save(Prefs.muted, m);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        PanelWell(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
          child: Column(
            children: [
              Text(
                'Música de fondo',
                style: GameFonts.body(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: PanelPal.muted),
              ),
              const SizedBox(height: 6),
              GameSelector(
                title: audio.track.title,
                subtitle: audio.track.description,
                previousTooltip: 'Tema anterior',
                nextTooltip: 'Tema siguiente',
                onPrevious: () => _step(-1),
                onNext: () => _step(1),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Botón para cerrar un panel, al pie.
Widget _done(BuildContext context, [String label = 'Listo']) => Padding(
      padding: const EdgeInsets.only(top: 18),
      child: ChunkyButton(
        label: label,
        icon: Icons.check_rounded,
        onPressed: () => Navigator.pop(context),
      ),
    );

/// Panel de audio (desde la pausa).
Future<void> showAudioPanel(BuildContext context) => showGamePanel<void>(
      context: context,
      builder: (context) => GamePanel(
        title: 'Audio',
        icon: Icons.volume_up_rounded,
        onClose: () => Navigator.pop(context),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [const AudioSettings(), _done(context)],
        ),
      ),
    );

/// Configuración del juego (desde el menú principal): audio y opciones del
/// juego. Las secciones nuevas se agregan aquí, cada una con su
/// [PanelSection]. [onBackdrop] recibe el fondo elegido y [onTutorial] se
/// llama (con el panel ya cerrado) para ver el tutorial.
Future<void> showConfigPanel(
  BuildContext context, {
  required GameBackdrop backdrop,
  required ValueChanged<GameBackdrop> onBackdrop,
  required VoidCallback onTutorial,
}) async {
  final tutorial = await showGamePanel<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setLocal) {
        Widget tile(IconData icon, String label, ButtonColors colors,
                VoidCallback onPressed) =>
            Expanded(
              child: ChunkyButton(
                label: label,
                icon: icon,
                colors: colors,
                size: ChunkySize.small,
                vertical: true,
                onPressed: onPressed,
              ),
            );
        return GamePanel(
          title: 'Configuración',
          icon: Icons.settings_rounded,
          onClose: () => Navigator.pop(context),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const PanelSection('Audio', icon: Icons.volume_up_rounded),
              const AudioSettings(),
              const SizedBox(height: 16),
              const PanelSection('Juego', icon: Icons.videogame_asset_rounded),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    tile(Icons.palette_rounded, 'Fondo de pantalla',
                        ButtonColors.pink, () async {
                      final b = await showBackdropPanel(context, backdrop);
                      if (b == null) return;
                      setLocal(() => backdrop = b);
                      onBackdrop(b);
                    }),
                    const SizedBox(width: 10),
                    tile(Icons.help_rounded, 'Cómo se juega',
                        ButtonColors.orange, () => showHowToPanel(context)),
                    const SizedBox(width: 10),
                    tile(
                        Icons.school_rounded,
                        'Ver tutorial',
                        ButtonColors.turquoise,
                        () => Navigator.pop(context, true)),
                  ],
                ),
              ),
              _done(context),
            ],
          ),
        );
      },
    ),
  );
  if (tutorial == true) onTutorial();
}

/// Ícono de cada tipo de juego.
IconData modeIcon(GameMode m) => switch (m) {
      GameMode.clasico => Icons.grid_on_rounded,
      GameMode.contrarreloj => Icons.timer_rounded,
      GameMode.comanda => Icons.receipt_long_rounded,
      GameMode.tapas => Icons.inventory_2_rounded,
      GameMode.fiesta => Icons.celebration_rounded,
    };

/// Tipos de juego, cada uno con su explicación. Cada tipo guarda sus
/// propias partidas. Devuelve el elegido (null si se cerró sin elegir).
Future<GameMode?> showModesPanel(BuildContext context, GameMode current) =>
    showGamePanel<GameMode>(
      context: context,
      builder: (context) => GamePanel(
        title: 'Tipos de juego',
        icon: Icons.extension_rounded,
        onClose: () => Navigator.pop(context),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final m in GameMode.values) ...[
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  GameAudio.shared.play(Sfx.boton);
                  Prefs.save(Prefs.mode, m.name);
                  Navigator.pop(context, m);
                },
                child: OptionCard(
                  icon: modeIcon(m),
                  title: m.title,
                  text: m.explain,
                  selected: m == current,
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );

/// Elige la dificultad. Cada una guarda su propia partida, así que cambiar
/// no hace perder nada. Devuelve la elegida (null si se cerró sin elegir).
Future<Difficulty?> showDifficultyPanel(
        BuildContext context, Difficulty current) =>
    showGamePanel<Difficulty>(
      context: context,
      builder: (context) => GamePanel(
        title: 'Dificultad',
        icon: Icons.local_fire_department_rounded,
        onClose: () => Navigator.pop(context),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Conforme avanzas, el tablero crece de 4×4 a 7×7. Cada '
              'corazón aguanta un chile; sin corazones, un chile termina la '
              'partida. Cada dificultad guarda su propia partida.',
              textAlign: TextAlign.center,
              style: GameFonts.body(
                  fontSize: 13.5, height: 1.4, color: PanelPal.muted),
            ),
            const SizedBox(height: 12),
            for (final d in Difficulty.values) ...[
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  GameAudio.shared.play(Sfx.boton);
                  Prefs.save(Prefs.difficulty, d.name);
                  Navigator.pop(context, d);
                },
                child: OptionCard(
                  icon: Icons.local_fire_department_rounded,
                  title: d.title,
                  text: '${d.blurb} ${heartsText(d)}',
                  selected: d == current,
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );

/// Antes de jugar se elige la dificultad. Cada tarjeta dice cómo va su
/// partida guardada. Devuelve la elegida (null si se cerró sin elegir).
Future<Difficulty?> showPlayPanel(
    BuildContext context, Difficulty current, GameMode mode) {
  final summaries = Future.wait([
    for (final d in Difficulty.values) Runs.summary(mode, d),
  ]);
  return showGamePanel<Difficulty>(
    context: context,
    builder: (context) => GamePanel(
      title: 'Elige la dificultad',
      icon: Icons.play_arrow_rounded,
      onClose: () => Navigator.pop(context),
      child: FutureBuilder<List<({int level, int hearts})?>>(
        future: summaries,
        builder: (context, snap) {
          final runs = snap.data;
          if (runs == null) return const SizedBox(height: 200);
          String hearts(int n) => switch (n) {
                0 => 'sin corazones',
                1 => 'con 1 corazón',
                _ => 'con $n corazones',
              };
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(modeIcon(mode), color: Pal.clay, size: 22),
                    const SizedBox(width: 6),
                    Text(mode.title,
                        style: GameFonts.body(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: PanelPal.muted)),
                  ],
                ),
              ),
              for (final d in Difficulty.values) ...[
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    GameAudio.shared.play(Sfx.boton);
                    Prefs.save(Prefs.difficulty, d.name);
                    Navigator.pop(context, d);
                  },
                  child: OptionCard(
                    icon: Icons.local_fire_department_rounded,
                    title: d.title,
                    text: switch (runs[d.index]) {
                      null => '${d.blurb} Partida nueva: empiezas '
                          '${hearts(d.startHearts)}.',
                      final r => 'Vas en el nivel ${r.level} '
                          '${hearts(r.hearts)}.',
                    },
                    selected: d == current,
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          );
        },
      ),
    ),
  );
}

/// "Empiezas con 2 corazones y ganas uno cada 3 niveles."
String heartsText(Difficulty d) {
  final start = switch (d.startHearts) {
    0 => 'Empiezas sin corazones',
    1 => 'Empiezas con 1 corazón',
    final n => 'Empiezas con $n corazones',
  };
  return '$start y ganas uno cada ${d.heartEvery} niveles '
      '(máximo $kMaxHearts).';
}

/// Mejores puntajes de cada tipo de juego y dificultad: el sazón total de
/// las partidas terminadas. [highlight] marca un lugar (el de la partida
/// que acaba de terminar).
Future<void> showScoresPanel(BuildContext context,
    {required Difficulty initial,
    GameMode initialMode = GameMode.clasico,
    int? highlight}) {
  var d = initial;
  var m = initialMode;
  return showGamePanel<void>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setLocal) => GamePanel(
        title: 'Mejores puntajes',
        icon: Icons.emoji_events_rounded,
        onClose: () => Navigator.pop(context),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GameSelector(
              title: m.title,
              subtitle: 'Tipo de juego',
              previousTooltip: 'Tipo anterior',
              nextTooltip: 'Tipo siguiente',
              onPrevious: () => setLocal(() {
                const all = GameMode.values;
                m = all[(m.index - 1 + all.length) % all.length];
              }),
              onNext: () => setLocal(() {
                const all = GameMode.values;
                m = all[(m.index + 1) % all.length];
              }),
            ),
            const SizedBox(height: 8),
            GameSelector(
              title: d.title,
              subtitle: 'Los ${Scores.keep} mejores',
              previousTooltip: 'Dificultad anterior',
              nextTooltip: 'Dificultad siguiente',
              onPrevious: () => setLocal(() {
                const all = Difficulty.values;
                d = all[(d.index - 1 + all.length) % all.length];
              }),
              onNext: () => setLocal(() {
                const all = Difficulty.values;
                d = all[(d.index + 1) % all.length];
              }),
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<ScoreEntry>>(
              key: ValueKey((m, d)),
              future: Scores.load(m, d),
              builder: (context, snap) {
                final list = snap.data;
                if (list == null) return const SizedBox(height: 80);
                if (list.isEmpty) {
                  return PanelWell(
                    child: Text(
                      'Aún no hay puntajes. Termina una partida de este '
                      'tipo y dificultad para aparecer aquí.',
                      textAlign: TextAlign.center,
                      style: GameFonts.body(
                          fontSize: 14, height: 1.4, color: PanelPal.muted),
                    ),
                  );
                }
                return Column(
                  children: [
                    for (var k = 0; k < list.length; k++)
                      _ScoreRow(
                        rank: k + 1,
                        entry: list[k],
                        highlight: d == initial &&
                            m == initialMode &&
                            highlight == k + 1,
                      ),
                  ],
                );
              },
            ),
            _done(context),
          ],
        ),
      ),
    ),
  );
}

class _ScoreRow extends StatelessWidget {
  const _ScoreRow(
      {required this.rank, required this.entry, required this.highlight});

  final int rank;
  final ScoreEntry entry;
  final bool highlight;

  static const _months = [
    'ene', 'feb', 'mar', 'abr', 'may', 'jun', //
    'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
  ];

  @override
  Widget build(BuildContext context) {
    final medal = switch (rank) {
      1 => const Color(0xFFF2B705),
      2 => const Color(0xFFB8C2CC),
      3 => const Color(0xFFCD7F45),
      _ => const Color(0xFFE6D3B5),
    };
    final date = entry.date;
    final when = '${date.day} ${_months[date.month - 1]} ${date.year}';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
      decoration: BoxDecoration(
        color: highlight ? const Color(0xFFFFF0C2) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: highlight ? Pal.marigold : const Color(0x33B5532B),
          width: highlight ? 3 : 1.5,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: medal, shape: BoxShape.circle),
            child: Text('$rank',
                style: GameFonts.display(fontSize: 17, color: PanelPal.ink)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(formatScore(entry.score),
                      style: GameFonts.display(
                          fontSize: 20, height: 1.1, color: Pal.clay)),
                ),
                Text(
                  '${entry.finished ? '¡Partida completa!' : 'Nivel ${entry.level}'}'
                  ' · $when',
                  style: GameFonts.body(fontSize: 12.5, color: PanelPal.muted),
                ),
              ],
            ),
          ),
          if (highlight)
            const Icon(Icons.star_rounded, color: Pal.marigold, size: 26),
        ],
      ),
    );
  }
}

/// Reglas del juego, en un panel.
Future<void> showHowToPanel(BuildContext context) {
  final p = GameFonts.body(fontSize: 15, height: 1.5, color: PanelPal.ink);
  final lines = [
    'Cada olla esconde un frijol (vale 1), un elote (vale 2), un aguacate '
        '(vale 3) o un chile muy picante. Al destapar un ingrediente, el '
        'sazón de la ronda se multiplica por su valor.',
    'Las pistas de cada fila y columna muestran la suma de sus valores '
        '(en la olla) y cuántos chiles tiene (un chile dibujado por cada '
        'uno; un chile con la señal de prohibido si no tiene ninguno). Su color avisa el '
        'peligro: verde sin chiles, amarillo 1, naranja 2 y rojo 3 o más.',
    'Superas el nivel al destapar todos los elotes y aguacates. Conforme '
        'avanzas, el tablero crece de 4×4 a 7×7; el sazón de cada nivel se '
        'suma a tu sazón total.',
    'Cada corazón aguanta un chile: si destapas uno, pierdes un corazón y '
        'sigues en el mismo tablero. Si te toca un chile sin corazones, se '
        'acaba la partida y tu sazón total entra a los mejores puntajes. '
        'Ganas corazones al avanzar (máximo $kMaxHearts).',
    'Para anotar, mantén presionada una olla: se abre un menú circular '
        'con el chile, el frijol, el elote y el aguacate. Toca uno para '
        'anotarlo (o quitarlo si ya estaba) y el menú se cierra.',
  ];
  return showGamePanel<void>(
    context: context,
    builder: (context) => GamePanel(
      title: 'Cómo se juega',
      icon: Icons.help_rounded,
      onClose: () => Navigator.pop(context),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(l, style: p),
            ),
          const SizedBox(height: 6),
          ChunkyButton(
            label: 'Entendido',
            icon: Icons.check_rounded,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    ),
  );
}

/// Elige el fondo del juego entre miniaturas animadas. Lo guarda y lo
/// devuelve (null si se cerró sin elegir).
Future<GameBackdrop?> showBackdropPanel(
    BuildContext context, GameBackdrop current) async {
  final chosen = await showGamePanel<GameBackdrop>(
    context: context,
    builder: (context) => GamePanel(
      title: 'Fondo del juego',
      icon: Icons.palette_rounded,
      onClose: () => Navigator.pop(context),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final b in GameBackdrop.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  GameAudio.shared.play(Sfx.boton);
                  Navigator.pop(context, b);
                },
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color:
                          b == current ? Pal.marigold : const Color(0x33B5532B),
                      width: b == current ? 3 : 1.5,
                    ),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          width: 84,
                          height: 56,
                          child: BackdropThumbnail(style: b),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              b.title,
                              style: GameFonts.body(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                  color: PanelPal.ink),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              b.description,
                              style: GameFonts.body(
                                  fontSize: 13,
                                  height: 1.3,
                                  color: PanelPal.muted),
                            ),
                          ],
                        ),
                      ),
                      if (b == current)
                        const Padding(
                          padding: EdgeInsets.only(left: 8),
                          child: Icon(Icons.check_circle_rounded,
                              color: Pal.marigold, size: 26),
                        ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
  if (chosen != null) await Prefs.save(Prefs.backdrop, chosen.name);
  return chosen;
}
