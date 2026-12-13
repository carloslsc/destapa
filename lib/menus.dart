import 'package:flutter/material.dart';

import 'audio.dart';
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

/// Tipos de juego. Por ahora solo el clásico; el espacio queda listo para
/// los que vengan.
Future<void> showModesPanel(BuildContext context) => showGamePanel<void>(
      context: context,
      builder: (context) => GamePanel(
        title: 'Tipos de juego',
        icon: Icons.extension_rounded,
        onClose: () => Navigator.pop(context),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const OptionCard(
              icon: Icons.grid_on_rounded,
              title: 'Clásico',
              text: 'Destapa todos los elotes y aguacates sin toparte un '
                  'chile, y sube de nivel.',
              selected: true,
            ),
            const SizedBox(height: 10),
            const OptionCard(
              icon: Icons.extension_rounded,
              title: 'Próximamente',
              text: 'Aquí aparecerán más formas de jugar.',
              locked: true,
            ),
            _done(context),
          ],
        ),
      ),
    );

/// Dificultad. Por ahora solo la normal (por niveles).
Future<void> showDifficultyPanel(BuildContext context) => showGamePanel<void>(
      context: context,
      builder: (context) => GamePanel(
        title: 'Dificultad',
        icon: Icons.local_fire_department_rounded,
        onClose: () => Navigator.pop(context),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const OptionCard(
              icon: Icons.local_fire_department_rounded,
              title: 'Normal',
              text: 'Sube de nivel al ganar; cada nivel trae más chiles.',
              selected: true,
            ),
            const SizedBox(height: 10),
            const OptionCard(
              icon: Icons.local_fire_department_rounded,
              title: 'Próximamente',
              text: 'Aquí podrás elegir qué tan difícil quieres el juego.',
              locked: true,
            ),
            _done(context),
          ],
        ),
      ),
    );

/// Reglas del juego, en un panel.
Future<void> showHowToPanel(BuildContext context) {
  final p = GameFonts.body(fontSize: 15, height: 1.5, color: PanelPal.ink);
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
