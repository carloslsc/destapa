import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Efectos de sonido (archivos en assets/sounds/, hechos con
/// tool/make_sounds.py).
/// [nota]: se abre el menú de notas; [lapiz]: se elige una nota;
/// [boton]: se toca un botón de menú; [corazon]: se gana un corazón.
enum Sfx {
  frijol,
  elote,
  aguacate,
  chile,
  fila,
  columna,
  nivel,
  nota,
  lapiz,
  boton,
  corazon
}

/// Temas de música de fondo.
enum MusicTrack {
  vals('Vals de la cocina', 'Marimba y arpa en tres por cuatro, tranquilo.'),
  son('Son de la tarde', 'Arpa y flauta, alegre pero suave.'),
  bolero('Bolero de sobremesa', 'Lento y romántico, para pensar con calma.'),
  mariachi('Serenata de mariachi',
      'Violines, trompetas, vihuela y guitarrón, al estilo jalisciense.'),
  cumbia('Cumbia del mercado', 'Acordeón, güiro y tumbadora, sabrosa.'),
  danzon('Danzón del portal', 'Clarinete y piano, elegante como en Veracruz.');

  const MusicTrack(this.title, this.description);

  final String title;
  final String description;

  String get asset => 'sounds/musica_$name.wav';

  static MusicTrack fromName(String? name) =>
      values.firstWhere((t) => t.name == name, orElse: () => son);
}

/// Efectos y música de fondo. Si algo falla al sonar, el juego sigue igual.
class GameAudio {
  GameAudio({this.enabled = true});

  /// El que usa el juego. Las pruebas lo cambian por uno apagado.
  static GameAudio shared = GameAudio();

  /// Sin esto no se crea ningún reproductor (pruebas).
  final bool enabled;

  /// Volúmenes de 0 a 1 (por defecto, música al 5 % y efectos al 10 %).
  static const defaultMusicVolume = 0.05;
  static const defaultSfxVolume = 0.10;
  double musicVolume = defaultMusicVolume;
  double sfxVolume = defaultSfxVolume;

  /// Silencia todo (música y efectos) sin perder los volúmenes.
  bool muted = false;
  MusicTrack track = MusicTrack.son;

  /// Ya se leyeron los ajustes guardados (ver `Prefs.loadAudio`).
  bool settingsLoaded = false;

  /// Los sonidos se mezclan entre sí. Por defecto, en Android cada
  /// reproductor pide el "foco de audio" y al sonar un efecto se detenía la
  /// música.
  static final _context =
      AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build();

  final Map<Sfx, AudioPlayer> _sfx = {};
  AudioPlayer? _music;
  MusicTrack? _loaded;
  bool _starting = false;
  bool _away = false;

  /// En web, el navegador no deja sonar nada antes del primer toque, y un
  /// intento antes de él se queda colgado (no falla). Por eso la música
  /// espera ese toque; en el teléfono arranca al abrir el juego.
  bool _touched = !kIsWeb;

  /// El jugador tocó la pantalla: desde ahora la música puede sonar.
  void userGesture() {
    _touched = true;
    ensureMusic();
  }

  bool get _musicAudible => !muted && musicVolume > 0;

  /// En Android la música va por SoundPool (modo de baja latencia), que la
  /// repite sin hueco al volver al inicio; MediaPlayer deja una pausa. Por
  /// eso cada tema pesa menos de 1 MB (el límite de SoundPool).
  static bool get _gaplessLoop =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Sonido de lo que se destapó: 0 chile, 1 frijol, 2 elote, 3 aguacate.
  static Sfx ingredient(int value) => switch (value) {
        0 => Sfx.chile,
        1 => Sfx.frijol,
        2 => Sfx.elote,
        _ => Sfx.aguacate,
      };

  Future<AudioPlayer> _player() async {
    final p = AudioPlayer();
    await p.setAudioContext(_context);
    return p;
  }

  void play(Sfx s, {Duration delay = Duration.zero}) {
    if (!enabled || muted || sfxVolume <= 0) return;
    if (delay > Duration.zero) {
      Timer(delay, () => play(s));
      return;
    }
    _guard(() async {
      final p = _sfx[s] ??= await _player();
      // Si ya sonaba, vuelve a empezar.
      if (p.state == PlayerState.playing) await p.stop();
      await p.play(AssetSource('sounds/${s.name}.wav'), volume: sfxVolume);
    });
  }

  /// Arranca la música si debe sonar. Se llama al abrir el juego y, por si
  /// no pudo empezar, con cada toque (ver [userGesture]).
  void ensureMusic() {
    if (!enabled || !_musicAudible || _away || _starting || !_touched) return;
    final m = _music;
    if (m != null && m.state == PlayerState.playing && _loaded == track) {
      return;
    }
    _starting = true;
    _guard(() async {
      var p = _music;
      if (p == null) {
        p = _music = await _player();
        if (_gaplessLoop) await p.setPlayerMode(PlayerMode.lowLatency);
      }
      await p.setReleaseMode(ReleaseMode.loop);
      await p.setVolume(musicVolume);
      if (p.state == PlayerState.paused && _loaded == track) {
        await p.resume();
      } else {
        _loaded = track;
        await p.play(AssetSource(track.asset));
      }
    })
        // Si el arranque se queda colgado, se puede volver a intentar.
        .timeout(const Duration(seconds: 4), onTimeout: () {})
        .whenComplete(() => _starting = false);
  }

  void _pauseMusic() => _guard(() async => _music?.pause());

  void setMusicVolume(double v) {
    musicVolume = v.clamp(0.0, 1.0);
    if (!enabled) return;
    if (!_musicAudible) {
      _pauseMusic();
      return;
    }
    _guard(() async => _music?.setVolume(musicVolume));
    ensureMusic();
  }

  void setSfxVolume(double v) => sfxVolume = v.clamp(0.0, 1.0);

  void setMuted(bool m) {
    muted = m;
    if (!enabled) return;
    if (m) {
      _pauseMusic();
      for (final p in _sfx.values) {
        _guard(() async => p.stop());
      }
    } else {
      ensureMusic();
    }
  }

  void setTrack(MusicTrack t) {
    track = t;
    ensureMusic();
  }

  /// La app pasó a segundo plano (o la pestaña se ocultó): pausa la música.
  void leave() {
    _away = true;
    _pauseMusic();
  }

  /// La app volvió.
  void back() {
    _away = false;
    ensureMusic();
  }

  Future<void> _guard(Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      // Sin sonido no pasa nada: el juego sigue. Al probar, se avisa en la
      // consola (por ejemplo, si falta reinstalar la app tras agregar el
      // paquete de audio).
      // En web también en la versión final: se ve en la consola del
      // navegador (F12).
      if (kDebugMode || kIsWeb) debugPrint('Destapa, audio: $e');
    }
  }
}
