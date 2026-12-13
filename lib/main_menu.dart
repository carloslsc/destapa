import 'dart:math';

import 'package:flutter/material.dart';

import 'audio.dart';
import 'game_logic.dart';
import 'scores.dart';
import 'game_screen.dart';
import 'menus.dart';
import 'palette.dart';
import 'settings.dart';
import 'widgets/backgrounds.dart';
import 'widgets/food_painters.dart';
import 'widgets/game_ui.dart';
import 'fonts.dart';

/// Pantalla de inicio: logo, personajes y los botones para jugar y
/// configurar.
class MainMenu extends StatefulWidget {
  const MainMenu({super.key});

  @override
  State<MainMenu> createState() => _MainMenuState();
}

class _MainMenuState extends State<MainMenu>
    with SingleTickerProviderStateMixin {
  final audio = GameAudio.shared;

  bool _loaded = false;
  GameBackdrop _backdrop = GameBackdrop.agave;
  Difficulty _difficulty = Difficulty.taquero;
  GameMode _mode = GameMode.clasico;

  bool _tutorialDone = false;

  /// Última partida jugada, si sigue en curso (para "Continuar").
  ({GameMode m, Difficulty d, int level, int hearts})? _last;

  /// Los personajes bailan por turnos, uno cada 2 s.
  late final AnimationController _dance =
      AnimationController(vsync: this, duration: const Duration(seconds: 8));

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduce) {
      _dance.stop();
    } else if (!_dance.isAnimating) {
      _dance.repeat();
    }
  }

  @override
  void dispose() {
    _dance.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final p = await Prefs.get();
    await Prefs.loadAudio(audio);
    final d = Difficulty.fromName(p?.getString(Prefs.difficulty));
    final lastName = p?.getString(Prefs.lastPlayed);
    final last = lastName == null ? null : Difficulty.fromName(lastName);
    final lastMode = GameMode.fromName(p?.getString(Prefs.lastMode));
    final run = last == null ? null : await Runs.summary(lastMode, last);
    if (!mounted) return;
    setState(() {
      _loaded = true;
      _backdrop = GameBackdropInfo.fromName(p?.getString(Prefs.backdrop));
      _difficulty = d;
      _mode = GameMode.fromName(p?.getString(Prefs.mode));
      _last = last == null || run == null
          ? null
          : (m: lastMode, d: last, level: run.level, hearts: run.hearts);
      _tutorialDone = p?.getBool(Prefs.tutorialDone) ?? false;
    });
    // La música empieza al abrir el juego, sin esperar un toque.
    audio.ensureMusic();
  }

  /// Regresa a la última partida, con su tipo, dificultad y tablero.
  Future<void> _continue(GameMode m, Difficulty d) async {
    await Prefs.save(Prefs.difficulty, d.name);
    await Prefs.save(Prefs.mode, m.name);
    if (!mounted) return;
    setState(() {
      _difficulty = d;
      _mode = m;
    });
    await _play();
  }

  /// Partida rápida: primero se elige la dificultad.
  Future<void> _quickPlay() async {
    final d = await showPlayPanel(context, _difficulty, _mode);
    if (d == null || !mounted) return;
    setState(() => _difficulty = d);
    await _play();
  }

  /// Entra al juego; con [tutorial], empieza por el tutorial.
  Future<void> _play({bool tutorial = false}) async {
    await Navigator.of(context).push(PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, __, ___) => GameScreen(tutorial: tutorial),
      transitionsBuilder: (_, anim, __, child) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(
          scale: Tween(begin: 1.06, end: 1.0)
              .animate(CurvedAnimation(parent: anim, curve: Curves.easeOut)),
          child: child,
        ),
      ),
    ));
    // Al volver, el nivel, el sazón o el fondo pudieron cambiar.
    if (mounted) _load();
  }

  void _toggleMute() {
    setState(() => audio.setMuted(!audio.muted));
    Prefs.save(Prefs.muted, audio.muted);
  }

  Future<void> _open(Future<void> Function(BuildContext) panel) async {
    await panel(context);
    if (mounted) setState(() {}); // por si cambió el silencio
  }

  @override
  Widget build(BuildContext context) {
    final dark = _backdrop.darkTone(1);
    return GameBackground(
      style: _backdrop,
      level: 1,
      mood: BackdropMood.playing,
      child: PalTone(
        dark: dark,
        child: Builder(
          builder: (context) => Scaffold(
            backgroundColor: _backdrop == GameBackdrop.classic
                ? Pal.page(context)
                : Colors.transparent,
            body: SafeArea(
              child: !_loaded ? const SizedBox.shrink() : _content(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final last = _tutorialDone ? _last : null;
    final play = _tutorialDone
        ? '${_mode.title} · elige la dificultad'
        : 'Empieza con un tutorial corto';
    return Stack(
      children: [
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 64, 22, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const _Logo(),
                  const SizedBox(height: 10),
                  _Characters(dance: _dance),
                  const SizedBox(height: 26),
                  if (last != null) ...[
                    ChunkyButton(
                      label: 'Continuar',
                      subtitle: '${last.m.title} · ${last.d.short} · '
                          'Nivel ${last.level}',
                      icon: Icons.play_arrow_rounded,
                      size: ChunkySize.big,
                      onPressed: () => _continue(last.m, last.d),
                    ),
                    const SizedBox(height: 16),
                  ],
                  ChunkyButton(
                    label: 'Partida rápida',
                    subtitle: play,
                    icon: Icons.play_arrow_rounded,
                    colors: last != null
                        ? ButtonColors.turquoise
                        : ButtonColors.green,
                    size: last != null ? ChunkySize.medium : ChunkySize.big,
                    onPressed: _quickPlay,
                  ),
                  const SizedBox(height: 16),
                  ChunkyButton(
                    label: 'Tipos de juego',
                    subtitle: _mode.title,
                    icon: modeIcon(_mode),
                    colors: ButtonColors.orange,
                    onPressed: () async {
                      final m = await showModesPanel(context, _mode);
                      if (m != null && mounted) setState(() => _mode = m);
                    },
                  ),
                  const SizedBox(height: 14),
                  ChunkyButton(
                    label: 'Dificultad',
                    subtitle: _difficulty.title,
                    icon: Icons.local_fire_department_rounded,
                    colors: ButtonColors.pink,
                    onPressed: () async {
                      final d = await showDifficultyPanel(context, _difficulty);
                      if (d != null && mounted) _load();
                    },
                  ),
                  const SizedBox(height: 14),
                  ChunkyButton(
                    label: 'Puntajes',
                    icon: Icons.emoji_events_rounded,
                    colors: ButtonColors.orange,
                    onPressed: () => showScoresPanel(context,
                        initial: _difficulty, initialMode: _mode),
                  ),
                  const SizedBox(height: 14),
                  ChunkyButton(
                    label: 'Configuración',
                    icon: Icons.settings_rounded,
                    colors: ButtonColors.turquoise,
                    onPressed: () => _open((context) => showConfigPanel(
                          context,
                          backdrop: _backdrop,
                          onBackdrop: (b) => setState(() => _backdrop = b),
                          onTutorial: () => _play(tutorial: true),
                        )),
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          top: 12,
          right: 14,
          child: ChunkyIconButton(
            icon: audio.muted
                ? Icons.volume_off_rounded
                : Icons.volume_up_rounded,
            tooltip: audio.muted ? 'Activar sonido' : 'Silenciar',
            onPressed: _toggleMute,
          ),
        ),
      ],
    );
  }
}

/// "DESTAPA" en letras gruesas crema con contorno de barro, un poco
/// inclinado, y la frase del juego abajo.
class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Transform.rotate(
          angle: -0.04,
          child: const FittedBox(
            fit: BoxFit.scaleDown,
            child: OutlinedTitle('Destapa', fontSize: 64),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: Pal.clay,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Pal.cream, width: 2.5),
          ),
          child: Text(
            '¡Destapa las ollas sin enchilarte!',
            textAlign: TextAlign.center,
            style: GameFonts.body(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: Pal.cream,
            ),
          ),
        ),
      ],
    );
  }
}

/// Frijol, elote, aguacate y chile, que bailan por turnos y parpadean.
class _Characters extends StatelessWidget {
  const _Characters({required this.dance});

  final Animation<double> dance;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: dance,
      builder: (context, _) {
        final t = dance.value * 4;
        // En pantallas angostas la fila se encoge.
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (k, v) in [(0, 1), (1, 2), (2, 3), (3, 0)])
                SizedBox(
                  width: 70,
                  height: 70,
                  child: CustomPaint(
                    painter: foodPainter(
                      v,
                      face: true,
                      motion: Motion(
                        dance: t >= k && t < k + 1 ? t - k : 0,
                        blink: _blink(t, k),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  /// Un parpadeo rápido a media vuelta, distinto para cada personaje.
  static double _blink(double t, int k) {
    final at = (k * 1.37 + 2.2) % 4;
    final d = (t - at).abs();
    return d < 0.05 ? cos(d / 0.05 * pi / 2) : 0;
  }
}
