import 'package:shared_preferences/shared_preferences.dart';

import 'audio.dart';

/// Ajustes y progreso guardados en el dispositivo. Si no se pueden leer o
/// guardar, el juego sigue con lo que tiene en memoria.
class Prefs {
  static const level = 'destapa_level';
  static const total = 'destapa_total';
  static const backdrop = 'destapa_backdrop';
  static const tutorialDone = 'destapa_tutorial_done';
  static const musicVolume = 'destapa_music_volume';
  static const sfxVolume = 'destapa_sfx_volume';
  static const muted = 'destapa_muted';
  static const musicTrack = 'destapa_music_track';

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
