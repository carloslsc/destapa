import 'package:shared_preferences/shared_preferences.dart';

import 'audio.dart';
import 'difficulty.dart';
import 'modes.dart';

/// Ajustes y progreso guardados en el dispositivo. Si no se pueden leer o
/// guardar, el juego sigue con lo que tiene en memoria.
class Prefs {
  static const difficulty = 'destapa_difficulty';

  /// Dificultad y tipo de juego de la última partida que se jugó (para
  /// "Continuar").
  static const lastPlayed = 'destapa_last_played';
  static const lastMode = 'destapa_last_mode';

  /// Tipo de juego elegido.
  static const mode = 'destapa_mode';
  static const backdrop = 'destapa_backdrop';
  static const tutorialDone = 'destapa_tutorial_done';
  static const musicVolume = 'destapa_music_volume';
  static const sfxVolume = 'destapa_sfx_volume';
  static const muted = 'destapa_muted';
  static const musicTrack = 'destapa_music_track';

  /// Partida en curso de cada tipo de juego y dificultad (JSON de
  /// `Game.toJson`). El clásico conserva las llaves de antes.
  static String run(GameMode m, Difficulty d) => m == GameMode.clasico
      ? 'destapa_run_${d.name}'
      : 'destapa_run_${m.name}_${d.name}';

  /// Mejores puntajes de cada tipo de juego y dificultad (ver
  /// `scores.dart`).
  static String scores(GameMode m, Difficulty d) => m == GameMode.clasico
      ? 'destapa_scores_${d.name}'
      : 'destapa_scores_${m.name}_${d.name}';

  static Future<void> remove(String key) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.remove(key);
    } catch (_) {
      // Guardar es opcional.
    }
  }

  static Future<SharedPreferences?> get() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(String key, Object value) async {
    try {
      final p = await SharedPreferences.getInstance();
      switch (value) {
        case final bool v:
          await p.setBool(key, v);
        case final int v:
          await p.setInt(key, v);
        case final double v:
          await p.setDouble(key, v);
        case final String v:
          await p.setString(key, v);
      }
    } catch (_) {
      // Guardar es opcional.
    }
  }

  /// Lee volúmenes, silencio y tema de música (una sola vez por [audio]).
  static Future<void> loadAudio(GameAudio audio) async {
    if (audio.settingsLoaded) return;
    final p = await get();
    if (p != null) {
      audio.musicVolume =
          p.getDouble(musicVolume) ?? GameAudio.defaultMusicVolume;
      audio.sfxVolume = p.getDouble(sfxVolume) ?? GameAudio.defaultSfxVolume;
      audio.muted = p.getBool(muted) ?? false;
      audio.track = MusicTrack.fromName(p.getString(musicTrack));
    }
    audio.settingsLoaded = true;
  }
}
