import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'audio.dart';
import 'game_logic.dart';
import 'palette.dart';
import 'tutorial.dart';
import 'widgets/backgrounds.dart';
import 'widgets/chile_flash.dart';
import 'widgets/flip_tile.dart';
import 'widgets/food_painters.dart';
import 'widgets/hint_box.dart';
import 'widgets/level_banner.dart';
import 'widgets/line_celebration.dart';
import 'widgets/radial_marks.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

/// Cuánto tiempo se quedan viendo los personajes la olla tocada antes de
/// regresar a ver al frente.
const lookAtDuration = Duration(milliseconds: 1300);

class _GameScreenState extends State<GameScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final audio = GameAudio.shared;

  final game = Game();
  bool loaded = false;
  GameBackdrop _backdrop = GameBackdrop.papelPicado;

  /// Última olla tocada: los personajes destapados voltean a verla un
  /// momento y luego regresan a ver al frente.
  int? _lookAt;
  Timer? _lookTimer;

  /// Sacudida del tablero al encontrar un chile.
  late final AnimationController _shake = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 520));

  /// Destello rojo de la pantalla al encontrar un chile.
  late final AnimationController _flash = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 650));
  Timer? _hitTimer;

  /// Brillo dorado de la pantalla al completar una fila o columna.
  late final AnimationController _goldFlash = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900));
  final List<Timer> _fxTimers = [];

  /// Destello verde de la pantalla al completar el nivel.
  late final AnimationController _greenFlash = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900));

  /// Letrero "¡Nivel completado!".
  late final AnimationController _winBanner = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2200));
  Timer? _winTimer;

  /// Letrero "¡Nivel fallido!" al tocar un chile.
  late final AnimationController _loseBanner = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2400));
  Timer? _loseTimer;
  String _loseText = '¡Nivel fallido!';
  String? _loseSubtitle;

  /// Al terminar la ronda, el jugador quitó el letrero para ver el tablero
  /// completo ("Ver el mapa"); el botón para seguir pasa abajo del tablero.
  bool _viewingMap = false;

  /// Paso actual del tutorial (nivel 0).
  int _step = 0;
  final _boardLink = LayerLink();
  final _boardKey = GlobalKey();
  Timer? _stepTimer;
  bool _reduceMotion = false;

  /// Celebraciones activas de filas o columnas completadas.
  final List<({int line, AnimationController ctrl})> _lineFx = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  /// La música se pausa con la app en segundo plano o la pestaña oculta.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        audio.back();
      case AppLifecycleState.paused || AppLifecycleState.hidden:
        audio.leave();
      default:
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lookTimer?.cancel();
    _hitTimer?.cancel();
    _shake.dispose();
    _flash.dispose();
    _goldFlash.dispose();
    _winTimer?.cancel();
    _greenFlash.dispose();
    _winBanner.dispose();
    _loseTimer?.cancel();
    _loseBanner.dispose();
    _stepTimer?.cancel();
    _clearLineFx();
    super.dispose();
  }

  /// Celebra una fila o columna completada (0-4 filas, 5-9 columnas).
  void _celebrate(int line) {
    _reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final ctrl =
        AnimationController(vsync: this, duration: lineCelebrationDuration);
    final fx = (line: line, ctrl: ctrl);
    _lineFx.add(fx);
    _goldFlash.forward(from: 0);
    // Segunda vibración cuando la pista da su gran salto.
    _fxTimers.add(Timer(lineCelebrationDuration * lineCelebrationHintTime,
        () => HapticFeedback.heavyImpact()));
    ctrl.forward().whenComplete(() {
      if (!mounted || !_lineFx.remove(fx)) return;
      ctrl.dispose();
      setState(() {});
    });
  }

  void _clearLineFx() {
    for (final t in _fxTimers) {
      t.cancel();
    }
    _fxTimers.clear();
    for (final fx in _lineFx) {
      fx.ctrl.dispose();
    }
    _lineFx.clear();
  }

  /// Saltito de la celda [r], [c] según las celebraciones activas.
  double _popScale(int r, int c) {
    var s = 1.0;
    for (final fx in _lineFx) {
      s *= linePopScale(fx.line, fx.ctrl.value, r, c);
    }
    return s;
  }

  /// Lanza la sacudida y el destello junto con la explosión de la tapa
  /// (la tapa sale al cuadro siguiente del toque).
  void _chileHit() {
    _reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    _hitTimer?.cancel();
    _hitTimer = Timer(Duration(milliseconds: _reduceMotion ? 0 : 40), () {
      if (!mounted) return;
      if (!_reduceMotion) _shake.forward(from: 0);
      _flash.forward(from: 0);
    });
    // El letrero sale cuando ya pasó la sacudida.
    if (game.tutorial) {
      _loseText = '¡Intenta en otro lado!';
      _loseSubtitle = 'Ese era un chile';
    } else {
      _loseText = '¡Nivel fallido!';
      _loseSubtitle = game.nextLevel < game.level
          ? 'Te tocó un chile · bajas al nivel ${game.nextLevel}'
          : 'Te tocó un chile';
    }
    _loseTimer?.cancel();
    _loseTimer = Timer(Duration(milliseconds: _reduceMotion ? 0 : 450), () {
      if (mounted) _showBanner(_loseBanner);
    });
  }

  /// Quita los letreros de nivel (al pasar de ronda o reiniciar).
  void _resetBanners() {
    _winTimer?.cancel();
    _loseTimer?.cancel();
    _greenFlash.reset();
    _winBanner.reset();
    _loseBanner.reset();
    _viewingMap = false;
  }

  Future<void> _load() async {
    var firstTime = false;
    try {
      final p = await SharedPreferences.getInstance();
      game.level = (p.getInt('destapa_level') ?? 1).clamp(1, 8).toInt();
      game.total = p.getInt('destapa_total') ?? 0;
      _backdrop = GameBackdropInfo.fromName(p.getString('destapa_backdrop'));
      audio.musicVolume =
          p.getDouble('destapa_music_volume') ?? GameAudio.defaultMusicVolume;
      audio.sfxVolume =
          p.getDouble('destapa_sfx_volume') ?? GameAudio.defaultSfxVolume;
      audio.muted = p.getBool('destapa_muted') ?? false;
      audio.track = MusicTrack.fromName(p.getString('destapa_music_track'));
      // La primera vez que se abre el juego en este dispositivo o navegador
      // empieza con el tutorial (y al terminarlo regresa al nivel guardado).
      firstTime = !(p.getBool('destapa_tutorial_done') ?? false);
    } catch (_) {
      // Si no se puede leer, se empieza desde el nivel 1.
    }
    if (firstTime) {
      game.startTutorial();
    } else {
      game.newRound();
    }
    if (mounted) setState(() => loaded = true);
    // La música empieza al abrir el juego, sin esperar un toque.
    audio.ensureMusic();
  }

  Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt('destapa_level', game.nextLevel);
      await p.setInt('destapa_total', game.total);
    } catch (_) {
      // Guardar es opcional; el juego sigue igual.
    }
  }

  void _tap(int i) {
    final step = _tutorialStep;
    if (step != null && !step.allowsTap(i)) {
      HapticFeedback.selectionClick();
      return;
    }
    final v = game.flip(i);
    _lookAt = i;
    _lookTimer?.cancel();
    _lookTimer = Timer(lookAtDuration, () {
      if (mounted) setState(() => _lookAt = null);
    });
    if (v == null) {
      setState(() {}); // olla ya destapada: solo cambia la mirada
      return;
    }
    audio.play(GameAudio.ingredient(v));
    if (v == 0) {
      HapticFeedback.heavyImpact();
      _chileHit();
    } else {
      HapticFeedback.lightImpact();
      if (game.justCompleted.isNotEmpty) HapticFeedback.mediumImpact();
      final won = game.status == RoundStatus.won;
      final lines = game.justCompleted;
      for (var k = 0; k < lines.length; k++) {
        _celebrate(lines[k]);
        // Al ganar suena la fanfarria del nivel en lugar de la de la línea.
        if (!won) {
          audio.play(lines[k] < 5 ? Sfx.fila : Sfx.columna,
              delay: Duration(milliseconds: 160 + k * 300));
        }
      }
      if (won) _levelWon();
    }
    if (!game.playing) _save();
    _checkStep();
    setState(() {});
  }

  /// Paso del tutorial en curso, o null fuera del tutorial.
  TutorialStep? get _tutorialStep =>
      game.tutorial ? kTutorialSteps[_step] : null;

  /// Si el jugador ya hizo lo que pide el paso, avanza al siguiente (con una
  /// pausa para que se vea lo que destapó).
  void _checkStep() {
    final step = _tutorialStep;
    if (step == null || _stepTimer != null || !step.done(game)) return;
    final win = step.goal == TutorialGoal.win;
    if (win) _markTutorialDone();
    // Al ganar, la tarjeta final sale cuando ya se fue el letrero.
    _stepTimer = Timer(Duration(milliseconds: win ? 2400 : 700), () {
      _stepTimer = null;
      if (mounted) setState(() => _step++);
    });
  }

  void _nextStep() => setState(() => _step++);

  /// Empieza (o repite) el tutorial.
  void _startTutorial() => setState(() {
        _resetRoundFx();
        _step = 0;
        game.startTutorial();
      });

  /// Termina o salta el tutorial y pasa a un tablero normal.
  void _finishTutorial() {
    _markTutorialDone();
    setState(() {
      _resetRoundFx();
      _step = 0;
      game.endTutorial();
    });
    _save();
  }

  Future<void> _markTutorialDone() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool('destapa_tutorial_done', true);
    } catch (_) {
      // Guardar es opcional.
    }
  }

  /// Quita celebraciones, letreros y miradas de la ronda anterior.
  void _resetRoundFx() {
    _stepTimer?.cancel();
    _stepTimer = null;
    _lookAt = null;
    _lookTimer?.cancel();
    _clearLineFx();
    _resetBanners();
  }

  /// Abre el menú circular de notas alrededor de la casilla [i].
  void _openMarks(int i, Rect rect) {
    if (!game.playing || game.open[i]) return;
    final step = _tutorialStep;
    if (step != null && !step.allowsMark(i)) {
      HapticFeedback.selectionClick();
      return;
    }
    HapticFeedback.mediumImpact();
    audio.play(Sfx.nota);
    showRadialMarks(
      context: context,
      anchor: rect,
      current: () => game.memo[i],
      onToggle: (m) {
        if (game.toggleMemo(i, m)) {
          HapticFeedback.selectionClick();
          audio.play(Sfx.lapiz); // lápiz rayando la nota
          _checkStep();
          setState(() {});
        }
      },
    );
  }

  void _quit() {
    game.quit();
    _save();
    setState(() {});
  }

  /// Destello verde y letrero al completar el nivel, después de que se vean
  /// la tapa volando y la celebración de la última línea.
  void _levelWon() {
    _reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    _winTimer?.cancel();
    _winTimer = Timer(Duration(milliseconds: _reduceMotion ? 0 : 300), () {
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      audio.play(Sfx.nivel);
      _greenFlash.forward(from: 0);
      _showBanner(_winBanner);
    });
  }

  /// Muestra un letrero de nivel. Al terminar la ronda se queda a la mitad
  /// de su animación (fijo, con su botón); en el tutorial entra y se va.
  void _showBanner(AnimationController banner) {
    if (game.tutorial || game.playing) {
      banner.forward(from: 0);
    } else {
      banner
        ..value = 0
        ..animateTo(0.5);
    }
  }

  /// Texto del botón para seguir después de la ronda.
  String get _nextLabel => switch (game.status) {
        RoundStatus.won =>
          game.nextLevel > game.level ? 'Siguiente nivel' : 'Siguiente ronda',
        RoundStatus.lost => 'Jugar otra vez',
        _ => 'Jugar otra ronda',
      };

  IconData get _nextIcon => game.status == RoundStatus.won
      ? Icons.arrow_forward_rounded
      : Icons.replay_rounded;

  /// Quita el letrero de fin de ronda para ver todo el tablero destapado.
  void _viewMap() {
    setState(() => _viewingMap = true);
    for (final banner in [_winBanner, _loseBanner]) {
      if (banner.value <= 0) continue;
      // Salta a la parte en que se desvanece y la recorre rápido.
      banner
        ..value = max(banner.value, 0.82)
        ..animateTo(1,
            duration: Duration(milliseconds: _reduceMotion ? 0 : 280));
    }
  }

  /// Botones al centro, debajo del letrero de fin de ronda: seguir y ver
  /// el mapa.
  Widget? _bannerAction(bool won) {
    if (game.playing || game.tutorial || _viewingMap) return null;
    final edge = won ? levelWinGreen : levelLostRed;
    const brown = Color(0xFF3B2314);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: edge, width: 3),
    );
    final text = GoogleFonts.figtree(fontWeight: FontWeight.w800, fontSize: 18);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 12,
      runSpacing: 10,
      children: [
        FilledButton.icon(
          onPressed: _next,
          icon: Icon(_nextIcon),
          label: Text(_nextLabel),
          style: FilledButton.styleFrom(
            backgroundColor: Pal.cream,
            foregroundColor: brown,
            elevation: 6,
            shadowColor: const Color(0x99000000),
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
            shape: shape,
            textStyle: text,
          ),
        ),
        FilledButton.icon(
          onPressed: _viewMap,
          icon: const Icon(Icons.map_rounded),
          label: const Text('Ver el mapa'),
          style: FilledButton.styleFrom(
            backgroundColor: Pal.cream.withValues(alpha: 0.92),
            foregroundColor: brown,
            elevation: 6,
            shadowColor: const Color(0x99000000),
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
            shape: shape,
            textStyle: text,
          ),
        ),
      ],
    );
  }

  /// Dirección (en pantalla) de la olla [r], [c] hacia la última tocada;
  /// la tocada, o si aún no se toca ninguna, mira al frente.
  Offset _lookFor(int r, int c) {
    final t = _lookAt;
    if (t == null || t == r * 5 + c) return Offset.zero;
    final d = Offset((t % 5 - c).toDouble(), (t ~/ 5 - r).toDouble());
    return d / d.distance;
  }

  void _next() => setState(() {
        _resetRoundFx();
        game.nextRound();
      });

  @override
  Widget build(BuildContext context) {
    // Cualquier toque puede arrancar la música (los navegadores no dejan
    // sonar nada antes del primer toque).
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => audio.userGesture(),
      child: _layers(context),
    );
  }

  Widget _layers(BuildContext context) {
    return Stack(
      children: [
        _page(context),
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _flash,
            builder: (context, _) => ChileFlash(
              progress: _flash.value,
              intensity: _reduceMotion ? 0.5 : 1,
            ),
          ),
        ),
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _goldFlash,
            builder: (context, _) => ChileFlash(
              progress: _goldFlash.value,
              intensity: _reduceMotion ? 0.25 : 0.45,
              color: Pal.marigold,
            ),
          ),
        ),
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _greenFlash,
            builder: (context, _) => ChileFlash(
              progress: _greenFlash.value,
              intensity: _reduceMotion ? 0.5 : 1,
              color: levelWinGreen,
            ),
          ),
        ),
        if (_tutorialStep case final step?)
          Positioned.fill(child: _tutorialLayer(step)),
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _winBanner,
            builder: (context, _) => LevelBanner(
              progress: _winBanner.value,
              reduced: _reduceMotion,
              action: _bannerAction(true),
            ),
          ),
        ),
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _loseBanner,
            builder: (context, _) => LevelBanner.failed(
              progress: _loseBanner.value,
              reduced: _reduceMotion,
              text: _loseText,
              subtitle: _loseSubtitle,
              action: _bannerAction(false),
            ),
          ),
        ),
      ],
    );
  }

  BackdropMood get _mood => switch (game.status) {
        RoundStatus.won => BackdropMood.won,
        RoundStatus.lost => BackdropMood.lost,
        _ => BackdropMood.playing,
      };

  Widget _page(BuildContext context) {
    final classic = _backdrop == GameBackdrop.classic;
    final page = Builder(builder: (context) {
      final ink = Pal.ink(context);
      Widget panel(Widget child) => classic
          ? child
          : Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                color: Pal.card(context).withValues(alpha: 0.86),
                borderRadius: BorderRadius.circular(16),
              ),
              child: child,
            );
      return Scaffold(
        backgroundColor: classic ? Pal.page(context) : Colors.transparent,
        body: SafeArea(
          child: !loaded
              ? const SizedBox.shrink()
              : Align(
                  alignment: Alignment.topCenter,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          panel(Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Destapa',
                                      style: GoogleFonts.bungee(
                                          fontSize: 42, height: 1, color: ink),
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: _toggleMute,
                                    tooltip: audio.muted
                                        ? 'Activar sonido'
                                        : 'Silenciar',
                                    color: ink,
                                    iconSize: 26,
                                    icon: Icon(audio.muted
                                        ? Icons.volume_off_outlined
                                        : Icons.volume_up_outlined),
                                  ),
                                  IconButton(
                                    onPressed: _openSettings,
                                    tooltip: 'Ajustes',
                                    color: ink,
                                    iconSize: 26,
                                    icon: const Icon(Icons.settings_outlined),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Destapa todos los elotes y aguacates sin '
                                'toparte un chile.',
                                style: GoogleFonts.figtree(
                                    fontSize: 15, color: Pal.muted(context)),
                              ),
                            ],
                          )),
                          const SizedBox(height: 16),
                          _scoreBar(context),
                          const SizedBox(height: 10),
                          _shakingBoard(),
                          const SizedBox(height: 14),
                          panel(Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // En el tutorial la guía habla en su tarjeta.
                              if (!game.tutorial) ...[
                                _status(context),
                                const SizedBox(height: 10),
                              ],
                              _controls(context),
                            ],
                          )),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
      );
    });
    return GameBackground(
      style: _backdrop,
      level: game.shownLevel,
      mood: _mood,
      child: classic
          ? page
          : PalTone(dark: _backdrop.darkTone(game.shownLevel), child: page),
    );
  }

  Future<void> _savePref(String key, Object value) async {
    try {
      final p = await SharedPreferences.getInstance();
      switch (value) {
        case final bool v:
          await p.setBool(key, v);
        case final double v:
          await p.setDouble(key, v);
        case final String v:
          await p.setString(key, v);
      }
    } catch (_) {
      // Guardar es opcional.
    }
  }

  void _toggleMute() {
    setState(() => audio.setMuted(!audio.muted));
    _savePref('destapa_muted', audio.muted);
  }

  /// Menú de ajustes (botón de engrane), al centro de la pantalla.
  Future<void> _openSettings() async {
    final action = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) {
          final ink = Pal.ink(context);
          final muted = Pal.muted(context);
          TextStyle label([double size = 15]) => GoogleFonts.figtree(
              fontSize: size, fontWeight: FontWeight.w700, color: ink);
          Widget section(String text) => Padding(
                padding: const EdgeInsets.fromLTRB(4, 14, 4, 4),
                child: Text(text.toUpperCase(),
                    style: GoogleFonts.figtree(
                        fontSize: 12,
                        letterSpacing: 0.8,
                        fontWeight: FontWeight.w800,
                        color: Pal.accent(context))),
              );
          Widget slider(String name, IconData icon, double value,
              ValueChanged<double> onChanged, ValueChanged<double> onEnd) {
            return Row(
              children: [
                Icon(icon, color: ink, size: 22),
                const SizedBox(width: 8),
                SizedBox(width: 64, child: Text(name, style: label(14))),
                Expanded(
                  child: Slider(
                    value: value,
                    activeColor: Pal.marigold,
                    label: '${(value * 100).round()} %',
                    divisions: 20,
                    semanticFormatterCallback: (v) =>
                        '$name ${(v * 100).round()} por ciento',
                    onChanged: onChanged,
                    onChangeEnd: onEnd,
                  ),
                ),
              ],
            );
          }

          Widget option(IconData icon, String title, String value,
              {String? subtitle, bool enabled = true, Color? color}) {
            return ListTile(
              enabled: enabled,
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: Icon(icon, color: enabled ? (color ?? ink) : null),
              title: Text(title,
                  style: label().copyWith(
                      color: enabled
                          ? (color ?? ink)
                          : muted.withValues(alpha: 0.5))),
              subtitle: subtitle == null
                  ? null
                  : Text(subtitle,
                      style: GoogleFonts.figtree(fontSize: 13, color: muted)),
              onTap: () => Navigator.pop(context, value),
            );
          }

          return Dialog(
            backgroundColor: Pal.card(context),
            insetPadding: const EdgeInsets.all(20),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.settings_outlined, color: ink),
                        const SizedBox(width: 8),
                        Text('Ajustes',
                            style: GoogleFonts.figtree(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: ink)),
                      ],
                    ),
                    section('Volumen'),
                    slider(
                        'Música', Icons.music_note_outlined, audio.musicVolume,
                        (v) {
                      setLocal(() => audio.setMusicVolume(v));
                    }, (v) => _savePref('destapa_music_volume', v)),
                    slider('Efectos', Icons.graphic_eq, audio.sfxVolume, (v) {
                      setLocal(() => audio.setSfxVolume(v));
                    }, (v) {
                      // Se escucha cómo quedó.
                      audio.play(Sfx.elote);
                      _savePref('destapa_sfx_volume', v);
                    }),
                    if (audio.muted)
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Text(
                          'El sonido está silenciado (botón de la bocina).',
                          style: GoogleFonts.figtree(
                              fontSize: 13, color: Pal.bad(context)),
                        ),
                      ),
                    section('Música de fondo'),
                    for (final t in MusicTrack.values)
                      ListTile(
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 4),
                        leading: Icon(
                          t == audio.track
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          color: t == audio.track ? Pal.marigold : muted,
                        ),
                        title: Text(t.title, style: label()),
                        subtitle: Text(t.description,
                            style: GoogleFonts.figtree(
                                fontSize: 13, color: muted)),
                        onTap: () {
                          setLocal(() => audio.setTrack(t));
                          _savePref('destapa_music_track', t.name);
                        },
                      ),
                    section('Juego'),
                    option(
                        Icons.palette_outlined, 'Fondo de pantalla', 'backdrop',
                        subtitle: _backdrop.title),
                    option(Icons.school_outlined, 'Ver tutorial', 'tutorial'),
                    option(Icons.help_outline, 'Cómo se juega', 'howto'),
                    option(Icons.restart_alt, 'Empezar desde cero', 'restart',
                        subtitle: 'Regresa al nivel 1 y borra el sazón total',
                        enabled: game.hasProgress,
                        color: Pal.bad(context)),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        style: TextButton.styleFrom(foregroundColor: ink),
                        child: const Text('Cerrar'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    if (!mounted) return;
    setState(() {}); // por si cambió el volumen o el silencio
    switch (action) {
      case 'backdrop':
        await _chooseBackdrop();
      case 'tutorial':
        _startTutorial();
      case 'howto':
        await _showHowTo();
      case 'restart':
        await _confirmRestart();
    }
  }

  /// Menú para elegir el fondo del juego.
  Future<void> _chooseBackdrop() async {
    final chosen = await showModalBottomSheet<GameBackdrop>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Pal.card(context),
      builder: (context) {
        final ink = Pal.ink(context);
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Fondo del juego',
                  style: GoogleFonts.figtree(
                      fontWeight: FontWeight.w800, fontSize: 20, color: ink),
                ),
                const SizedBox(height: 12),
                for (final b in GameBackdrop.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: b == _backdrop
                          ? Pal.marigold.withValues(alpha: 0.18)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => Navigator.pop(context, b),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 84,
                                height: 56,
                                child: BackdropThumbnail(style: b),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      b.title,
                                      style: GoogleFonts.figtree(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 16,
                                          color: ink),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      b.description,
                                      style: GoogleFonts.figtree(
                                          fontSize: 13,
                                          height: 1.3,
                                          color: Pal.muted(context)),
                                    ),
                                  ],
                                ),
                              ),
                              if (b == _backdrop)
                                const Padding(
                                  padding: EdgeInsets.only(left: 8),
                                  child: Icon(Icons.check_circle,
                                      color: Pal.marigold),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (chosen == null || !mounted) return;
    setState(() => _backdrop = chosen);
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('destapa_backdrop', chosen.name);
    } catch (_) {
      // Guardar es opcional.
    }
  }

  Widget _scoreBar(BuildContext context) {
    Widget box(String label, int value) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Pal.card(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0x40B5532B), width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.figtree(
                    fontSize: 12, color: Pal.muted(context))),
            Text('$value',
                style: GoogleFonts.bungee(
                    fontSize: 22, height: 1.2, color: Pal.accent(context))),
          ],
        ),
      );
    }

    return Row(
      children: [
        box('Nivel', game.shownLevel),
        const SizedBox(width: 8),
        Expanded(child: box('Sazón de la ronda', game.round)),
        const SizedBox(width: 8),
        Expanded(child: box('Sazón total', game.total)),
      ],
    );
  }

  /// Tablero con la sacudida del chile: vaivén horizontal rápido, un poco de
  /// rebote vertical y giro leve, que se apagan hacia el final.
  Widget _shakingBoard() {
    final board = _board();
    // La tarjeta del tutorial se acomoda respecto al tablero.
    return CompositedTransformTarget(
      link: _boardLink,
      child: KeyedSubtree(key: _boardKey, child: _shakeOf(board)),
    );
  }

  Widget _shakeOf(Widget board) {
    return AnimatedBuilder(
      animation: _shake,
      child: board,
      builder: (context, child) {
        // Siempre los mismos Transform (en reposo no mueven nada): si la
        // estructura cambiara al empezar la sacudida, Flutter volvería a
        // crear todas las ollas y la tapa del chile desaparecería.
        final f = _shake.value;
        final damp = f == 0 || f == 1 ? 0.0 : (1 - f) * (1 - f);
        return Transform.translate(
          offset: Offset(
            sin(f * pi * 9) * 12 * damp,
            cos(f * pi * 7) * 3 * damp,
          ),
          child: Transform.rotate(
            angle: sin(f * pi * 6) * 0.012 * damp,
            child: child,
          ),
        );
      },
    );
  }

  Widget _board() {
    // Ollas de barro sobre un mantel de rayas con flecos.
    return CustomPaint(
      painter: const TableclothPainter(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 20, 12, 20),
        child: LayoutBuilder(builder: (context, cons) {
          const gap = 6.0;
          final size = (cons.maxWidth - gap * 5) / 6;
          // Se redibuja en cada cuadro mientras haya celebraciones de línea.
          return AnimatedBuilder(
            animation: Listenable.merge([for (final fx in _lineFx) fx.ctrl]),
            builder: (context, _) => Stack(
              clipBehavior: Clip.none,
              children: [
                Column(
                  children: [
                    for (var r = 0; r < 6; r++)
                      Padding(
                        padding: EdgeInsets.only(bottom: r < 5 ? gap : 0),
                        child: Row(
                          children: [
                            for (var c = 0; c < 6; c++)
                              Padding(
                                padding:
                                    EdgeInsets.only(right: c < 5 ? gap : 0),
                                child: SizedBox(
                                  width: size,
                                  height: size,
                                  child: Transform.scale(
                                    scale: _reduceMotion ? 1 : _popScale(r, c),
                                    child: _cell(r, c),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
                if (_lineFx.isNotEmpty)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: LineCelebrationPainter(
                          active: [
                            for (final fx in _lineFx) (fx.line, fx.ctrl.value)
                          ],
                          cell: size,
                          gap: gap,
                          labelStyle: GoogleFonts.bungee(
                              fontSize: size * 0.34, height: 1),
                          reduced: _reduceMotion,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _cell(int r, int c) {
    if (r < 5 && c < 5) {
      final i = r * 5 + c;
      final order = game.revealOrder[i];
      final v = game.board[i];
      final notes = [
        for (final m in Mark.values)
          if (game.memo[i].contains(m)) valueName(Mark.values.indexOf(m))
      ];
      final label = game.open[i]
          ? (v == 0 ? 'Chile' : '${valueName(v)}, vale $v')
          : 'Fila ${r + 1}, columna ${c + 1}, olla tapada'
              '${notes.isEmpty ? '' : ', notas: ${notes.join(', ')}'}';
      final tile = FlipTile(
        key: ValueKey('${game.roundId}-$i'),
        value: v,
        open: game.open[i],
        late: order != null,
        won: game.status == RoundStatus.won,
        hit: game.hitIndex == i,
        delay: Duration(milliseconds: (order ?? 0) * 45),
        marks: game.memo[i],
        semanticLabel: label,
        onTap: () => _tap(i),
        onLongPress: (rect) => _openMarks(i, rect),
        look: _lookFor(r, c),
      );
      final step = _tutorialStep;
      return _Spot(
        ring: step != null && step.rings.contains(i) && !game.open[i],
        dim: step != null && step.dims(i) && !game.open[i],
        child: tile,
      );
    }
    if (r < 5 || c < 5) {
      final idx = r < 5 ? game.rowIdx(r) : game.colIdx(c);
      final sum = game.sumOf(idx);
      final bombs = game.bombsOf(idx);
      final name = r < 5 ? 'Fila ${r + 1}' : 'Columna ${c + 1}';
      final line = r < 5 ? r : 5 + c;
      return _Spot(
        ring: _tutorialStep?.hints.contains(line) ?? false,
        circle: false,
        child: HintBox(
          sum: sum,
          bombs: bombs,
          label: '$name: suma $sum, $bombs chiles, '
              '${dangerName[Pal.dangerLevel(bombs)]}',
        ),
      );
    }
    // La esquina queda libre: el nivel se muestra arriba, fuera del tablero.
    return const SizedBox.shrink();
  }

  Widget _status(BuildContext context) {
    final Color color;
    switch (game.tone) {
      case Tone.good:
        color = Pal.good(context);
      case Tone.bad:
        color = Pal.bad(context);
      case Tone.neutral:
        color = Pal.ink(context);
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Semantics(
        liveRegion: true,
        child: Text(
          game.message,
          style: GoogleFonts.figtree(
            fontSize: 16,
            height: 1.4,
            color: color,
            fontWeight:
                game.tone == Tone.neutral ? FontWeight.w400 : FontWeight.w600,
          ),
        ),
      ),
    );
  }

  ButtonStyle _outlined(BuildContext context) {
    final ink = Pal.ink(context);
    return OutlinedButton.styleFrom(
      foregroundColor: ink,
      // Desactivado, en el tono del panel (legible sobre fondos oscuros).
      disabledForegroundColor: ink.withValues(alpha: 0.4),
      side: BorderSide(color: ink, width: 2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      textStyle: GoogleFonts.figtree(fontWeight: FontWeight.w800, fontSize: 16),
    );
  }

  Widget _controls(BuildContext context) {
    final step = _tutorialStep;
    if (step != null) {
      // En el tutorial no se retira ni se reinicia; el botón solo se muestra
      // (y se resalta cuando la guía lo explica).
      if (!game.playing) return const SizedBox.shrink();
      return _Spot(
        ring: step.quit,
        circle: false,
        child: OutlinedButton(
          onPressed: null,
          style: _outlined(context),
          child: const Text('Retirarse con el sazón'),
        ),
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        // Al ganar o perder, el botón va al centro, con el letrero; aquí solo
        // queda para cuando el jugador se retira o está viendo el mapa.
        if (game.status == RoundStatus.quit || (!game.playing && _viewingMap))
          FilledButton.icon(
            onPressed: _next,
            icon: Icon(_nextIcon),
            label: Text(_nextLabel),
            style: FilledButton.styleFrom(
              backgroundColor: Pal.ink(context),
              foregroundColor: Pal.page(context),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              textStyle: GoogleFonts.figtree(
                  fontWeight: FontWeight.w800, fontSize: 16),
            ),
          ),
        if (game.playing)
          OutlinedButton(
            onPressed: game.round > 0 ? _quit : null,
            style: _outlined(context),
            child: const Text('Retirarse con el sazón'),
          ),
      ],
    );
  }

  /// Capa del tutorial: la tarjeta de la guía y, en los pasos de mensaje,
  /// una cortina que oscurece todo menos el tablero y no deja tocar nada
  /// fuera de la tarjeta.
  Widget _tutorialLayer(TutorialStep step) {
    _reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final box = _boardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) {
      // El tablero aún no se acomoda: se intenta en el siguiente cuadro.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
      return const SizedBox.shrink();
    }
    // Copia: el tamaño de otro objeto no se puede reusar tal cual.
    final board = Size.copy(box.size);
    final modal = step.modal;
    final (Alignment target, Alignment follower, Offset offset) = !modal
        ? (Alignment.topCenter, Alignment.bottomCenter, const Offset(0, -6))
        : switch (step.card) {
            CardSpot.top => (
                Alignment.topCenter,
                Alignment.topCenter,
                const Offset(0, 14)
              ),
            CardSpot.bottom => (
                Alignment.bottomCenter,
                Alignment.bottomCenter,
                const Offset(0, -14)
              ),
            CardSpot.center => (
                Alignment.center,
                Alignment.center,
                Offset.zero
              ),
          };
    return Stack(
      children: [
        if (modal) ...[
          // Bloquea los toques fuera de la tarjeta.
          const Positioned.fill(
            child: ModalBarrier(dismissible: false, color: Colors.transparent),
          ),
          // Oscurece todo menos el tablero.
          CompositedTransformFollower(
            link: _boardLink,
            showWhenUnlinked: false,
            child: IgnorePointer(
              child: CustomPaint(
                size: board,
                painter: const _SpotlightPainter(),
              ),
            ),
          ),
        ],
        CompositedTransformFollower(
          link: _boardLink,
          showWhenUnlinked: false,
          targetAnchor: target,
          followerAnchor: follower,
          offset: offset,
          child: SizedBox(
            width: board.width - 16,
            // En cada paso la tarjeta tiembla girando de un lado a otro, como
            // un teléfono que vibra, y se calma.
            child: TweenAnimationBuilder<double>(
              key: ValueKey(_step),
              tween: Tween(begin: 0, end: 1),
              duration: Duration(milliseconds: _reduceMotion ? 0 : 550),
              builder: (context, t, child) => Transform.rotate(
                angle: t >= 1 ? 0 : sin(t * pi * 8) * 0.045 * (1 - t),
                child: child,
              ),
              child: _tutorialCard(context, step),
            ),
          ),
        ),
      ],
    );
  }

  /// Tarjeta de la guía del tutorial: el aguacate explica el paso.
  Widget _tutorialCard(BuildContext context, TutorialStep step) {
    final ink = Pal.ink(context);
    final last = step.goal == TutorialGoal.finish;
    final compact = TextButton.styleFrom(
      foregroundColor: Pal.muted(context),
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      textStyle: GoogleFonts.figtree(fontWeight: FontWeight.w700, fontSize: 14),
    );
    return Material(
      type: MaterialType.transparency,
      child: Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 6),
          decoration: BoxDecoration(
            color: Pal.card(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Pal.marigold, width: 2),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x59000000),
                  blurRadius: 14,
                  offset: Offset(0, 4)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 40,
                    height: 40,
                    child: CustomPaint(painter: foodPainter(3, face: true)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      step.text,
                      style: GoogleFonts.figtree(
                          fontSize: 14.5, height: 1.35, color: ink),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  // El grupo de la izquierda se encoge si no cabe.
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        children: [
                          Text(
                            'Paso ${_step + 1}/${kTutorialSteps.length}',
                            style: GoogleFonts.figtree(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: Pal.accent(context)),
                          ),
                          if (!last)
                            TextButton(
                              onPressed: _finishTutorial,
                              style: compact,
                              child: const Text('Saltar tutorial'),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (step.modal)
                    FilledButton(
                      onPressed: last ? _finishTutorial : _nextStep,
                      style: FilledButton.styleFrom(
                        backgroundColor: ink,
                        foregroundColor: Pal.page(context),
                        visualDensity: VisualDensity.compact,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                        textStyle: GoogleFonts.figtree(
                            fontWeight: FontWeight.w800, fontSize: 14),
                      ),
                      child: Text(last
                          ? 'Empezar nivel ${game.afterTutorial}'
                          : 'Siguiente'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Pide confirmación y empieza de cero (nivel 1, sazón total en 0).
  Future<void> _confirmRestart() async {
    final ink = Pal.ink(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Pal.card(context),
        title: Text(
          '¿Empezar desde el nivel 1?',
          style: GoogleFonts.figtree(
              fontWeight: FontWeight.w800, fontSize: 20, color: ink),
        ),
        content: Text(
          'Vas a perder tu nivel (${game.shownLevel}) y tu sazón total '
          '(${game.total}). No se puede deshacer.',
          style: GoogleFonts.figtree(
              fontSize: 15, height: 1.4, color: Pal.muted(context)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(foregroundColor: ink),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: Pal.bad(context),
              foregroundColor: Colors.white,
            ),
            child: const Text('Empezar de cero'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _resetRoundFx();
      game.restart();
    });
    _save();
  }

  /// Reglas del juego, en un cuadro de diálogo.
  Future<void> _showHowTo() {
    final muted = Pal.muted(context);
    final p = GoogleFonts.figtree(fontSize: 15, height: 1.5, color: muted);
    const lines = [
      'Cada olla esconde un frijol (vale 1), un elote (vale 2), un aguacate '
          '(vale 3) o un chile muy picante. Al destapar un ingrediente, el '
          'sazón de la ronda se multiplica por su valor.',
      'Las pistas de cada fila y columna muestran la suma de sus valores '
          '(en la olla) y cuántos chiles tiene (un chile dibujado por cada '
          'uno; un chile con la señal de prohibido si no tiene ninguno). Su color avisa el '
          'peligro: verde sin chiles, amarillo 1, naranja 2 y rojo 3 o más.',
      'Ganas la ronda al destapar todos los elotes y aguacates, y subes de '
          'nivel. Si te toca un chile pierdes el sazón de la ronda y se '
          'muestran todos los chiles en rojo. Si destapaste menos ollas que '
          'tu nivel, bajas de nivel.',
      'Para anotar, mantén presionada una olla: se abre un menú circular '
          'con el chile, el frijol, el elote y el aguacate. Toca uno para '
          'anotarlo (o quitarlo si ya estaba) y el menú se cierra.',
    ];
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Pal.card(context),
        title: Text('Cómo se juega',
            style: GoogleFonts.figtree(
                fontWeight: FontWeight.w800,
                fontSize: 20,
                color: Pal.ink(context))),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final l in lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(l, style: p),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            style: TextButton.styleFrom(foregroundColor: Pal.ink(context)),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }
}

/// Resalta (aro dorado) o atenúa una olla, pista o botón durante el
/// tutorial. Siempre arma los mismos widgets, para que las ollas no se
/// vuelvan a crear al cambiar de paso.
class _Spot extends StatelessWidget {
  const _Spot({
    required this.child,
    this.ring = false,
    this.dim = false,
    this.circle = true,
  });

  final Widget child;
  final bool ring;
  final bool dim;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    const d = Duration(milliseconds: 220);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        AnimatedOpacity(opacity: dim ? 0.4 : 1, duration: d, child: child),
        Positioned(
          left: -3,
          top: -3,
          right: -3,
          bottom: -3,
          child: IgnorePointer(
            child: AnimatedOpacity(
              opacity: ring ? 1 : 0,
              duration: d,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: circle ? BoxShape.circle : BoxShape.rectangle,
                  borderRadius: circle ? null : BorderRadius.circular(14),
                  border: Border.all(color: Pal.marigold, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: Pal.marigold.withValues(alpha: 0.55),
                      blurRadius: 10,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Cortina oscura alrededor del tablero, con un hueco del tamaño del
/// tablero para que se vea sin oscurecer.
class _SpotlightPainter extends CustomPainter {
  const _SpotlightPainter();

  @override
  void paint(Canvas c, Size s) {
    final hole =
        RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(10));
    c.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Rect.fromLTRB(-4000, -4000, s.width + 4000, s.height + 4000))
        ..addRRect(hole),
      Paint()..color = const Color(0x8C000000),
    );
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter old) => false;
}
