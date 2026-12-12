import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'game_logic.dart';
import 'palette.dart';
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

class _GameScreenState extends State<GameScreen> with TickerProviderStateMixin {
  final game = Game();
  bool loaded = false;
  GameBackdrop _backdrop = GameBackdrop.classic;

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
  String? _loseSubtitle;
  bool _reduceMotion = false;

  /// Celebraciones activas de filas o columnas completadas.
  final List<({int line, AnimationController ctrl})> _lineFx = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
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
    _loseSubtitle = game.nextLevel < game.level
        ? 'Te tocó un chile · bajas al nivel ${game.nextLevel}'
        : 'Te tocó un chile';
    _loseTimer?.cancel();
    _loseTimer = Timer(Duration(milliseconds: _reduceMotion ? 0 : 450), () {
      if (mounted) _loseBanner.forward(from: 0);
    });
  }

  /// Quita los letreros de nivel (al pasar de ronda o reiniciar).
  void _resetBanners() {
    _winTimer?.cancel();
    _loseTimer?.cancel();
    _greenFlash.reset();
    _winBanner.reset();
    _loseBanner.reset();
  }

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      game.level = (p.getInt('destapa_level') ?? 1).clamp(1, 8).toInt();
      game.total = p.getInt('destapa_total') ?? 0;
      _backdrop = GameBackdropInfo.fromName(p.getString('destapa_backdrop'));
    } catch (_) {
      // Si no se puede leer, se empieza desde el nivel 1.
    }
    game.newRound();
    if (mounted) setState(() => loaded = true);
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
    if (v == 0) {
      HapticFeedback.heavyImpact();
      _chileHit();
    } else {
      HapticFeedback.lightImpact();
      if (game.justCompleted.isNotEmpty) HapticFeedback.mediumImpact();
      game.justCompleted.forEach(_celebrate);
      if (game.status == RoundStatus.won) _levelWon();
    }
    if (!game.playing) _save();
    setState(() {});
  }

  /// Abre el menú circular de notas alrededor de la casilla [i].
  void _openMarks(int i, Rect rect) {
    if (!game.playing || game.open[i]) return;
    HapticFeedback.mediumImpact();
    showRadialMarks(
      context: context,
      anchor: rect,
      current: () => game.memo[i],
      onToggle: (m) {
        if (game.toggleMemo(i, m)) {
          HapticFeedback.selectionClick();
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
      _greenFlash.forward(from: 0);
      _winBanner.forward(from: 0);
    });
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
        _lookAt = null;
        _lookTimer?.cancel();
        _clearLineFx();
        _resetBanners();
        game.nextRound();
      });

  @override
  Widget build(BuildContext context) {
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
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _winBanner,
            builder: (context, _) => LevelBanner(
              progress: _winBanner.value,
              reduced: _reduceMotion,
            ),
          ),
        ),
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _loseBanner,
            builder: (context, _) => LevelBanner.failed(
              progress: _loseBanner.value,
              reduced: _reduceMotion,
              subtitle: _loseSubtitle,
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
                                    onPressed: _chooseBackdrop,
                                    tooltip: 'Cambiar fondo',
                                    color: ink,
                                    iconSize: 26,
                                    icon: const Icon(Icons.palette_outlined),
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
                              _status(context),
                              const SizedBox(height: 10),
                              _controls(context),
                              const SizedBox(height: 12),
                              _howTo(context),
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
      return FlipTile(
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
    }
    if (r < 5 || c < 5) {
      final idx = r < 5 ? game.rowIdx(r) : game.colIdx(c);
      final sum = game.sumOf(idx);
      final bombs = game.bombsOf(idx);
      final name = r < 5 ? 'Fila ${r + 1}' : 'Columna ${c + 1}';
      return HintBox(
        sum: sum,
        bombs: bombs,
        label: '$name: suma $sum, $bombs chiles, '
            '${dangerName[Pal.dangerLevel(bombs)]}',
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
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (!game.playing)
          FilledButton(
            onPressed: _next,
            style: FilledButton.styleFrom(
              backgroundColor: Pal.ink(context),
              foregroundColor: Pal.page(context),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              textStyle: GoogleFonts.figtree(
                  fontWeight: FontWeight.w800, fontSize: 16),
            ),
            child: const Text('Jugar otra ronda'),
          ),
        if (game.playing)
          OutlinedButton(
            onPressed: game.round > 0 ? _quit : null,
            style: _outlined(context),
            child: const Text('Retirarse con el sazón'),
          ),
        TextButton.icon(
          onPressed: game.hasProgress ? _confirmRestart : null,
          style: TextButton.styleFrom(
            foregroundColor: Pal.muted(context),
            disabledForegroundColor: Pal.muted(context).withValues(alpha: 0.45),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            textStyle:
                GoogleFonts.figtree(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          icon: const Icon(Icons.restart_alt, size: 20),
          label: const Text('Empezar desde el nivel 1'),
        ),
      ],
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
      _clearLineFx();
      _resetBanners();
      _lookAt = null;
      _lookTimer?.cancel();
      game.restart();
    });
    _save();
  }

  Widget _howTo(BuildContext context) {
    final muted = Pal.muted(context);
    final p = GoogleFonts.figtree(fontSize: 15, height: 1.5, color: muted);
    const lines = [
      'Cada olla esconde un frijol (vale 1), un elote (vale 2), un aguacate '
          '(vale 3) o un chile muy picante. Al destapar un ingrediente, el '
          'sazón de la ronda se multiplica por su valor.',
      'Las pistas de cada fila y columna muestran la suma de sus valores '
          '(en la olla) y cuántos chiles tiene (un chile dibujado por cada uno). '
          'Su color '
          'avisa el peligro: verde sin chiles, amarillo 1, naranja 2 y rojo '
          '3 o más.',
      'Ganas la ronda al destapar todos los elotes y aguacates, y subes de '
          'nivel. Si te toca un chile pierdes el sazón de la ronda y se '
          'muestran todos los chiles en rojo. Si destapaste menos ollas que '
          'tu nivel, bajas de nivel.',
      'Para anotar, mantén presionada una olla: se abre un menú circular '
          'con el chile, el frijol, el elote y el aguacate. Toca uno para '
          'anotarlo (o quitarlo si ya estaba) y el menú se cierra.',
    ];
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: EdgeInsets.zero,
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        iconColor: Pal.ink(context),
        collapsedIconColor: Pal.ink(context),
        title: Text(
          'Cómo se juega',
          style: GoogleFonts.figtree(
              fontWeight: FontWeight.w600,
              fontSize: 15,
              color: Pal.ink(context)),
        ),
        children: [
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(l, style: p),
            ),
        ],
      ),
    );
  }
}
