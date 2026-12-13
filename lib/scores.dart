import 'dart:convert';

import 'difficulty.dart';
import 'modes.dart';
import 'settings.dart';

/// Un puntaje: el sazón total de una partida terminada.
class ScoreEntry {
  const ScoreEntry({
    required this.score,
    required this.level,
    required this.finished,
    required this.date,
  });

  final int score;

  /// Nivel en que terminó la partida.
  final int level;

  /// Superó el último nivel.
  final bool finished;
  final DateTime date;

  Map<String, Object> toJson() => {
        'score': score,
        'level': level,
        'finished': finished,
        'date': date.millisecondsSinceEpoch,
      };

  static ScoreEntry? fromJson(Object? json) {
    if (json is! Map) return null;
    try {
      return ScoreEntry(
        score: (json['score'] as num).toInt(),
        level: (json['level'] as num).toInt(),
        finished: json['finished'] == true,
        date:
            DateTime.fromMillisecondsSinceEpoch((json['date'] as num).toInt()),
      );
    } catch (_) {
      return null;
    }
  }
}

/// Mejores puntajes guardados en el dispositivo, por dificultad.
class Scores {
  /// Cuántos puntajes se guardan por dificultad.
  static const keep = 10;

  static Future<List<ScoreEntry>> load(GameMode m, Difficulty d) async {
    final p = await Prefs.get();
    final raw = p?.getString(Prefs.scores(m, d));
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return [];
      return [
        for (final e in list)
          if (ScoreEntry.fromJson(e) case final entry?) entry
      ];
    } catch (_) {
      return [];
    }
  }

  /// Agrega un puntaje y devuelve su lugar (1 = el mejor), o null si no
  /// entró entre los [keep] mejores.
  static Future<int?> add(GameMode m, Difficulty d, ScoreEntry entry) async {
    final list = await load(m, d)
      ..add(entry);
    // Más sazón primero; en empate, el que llegó más lejos y luego el más
    // antiguo.
    list.sort((a, b) {
      final c = b.score.compareTo(a.score);
      if (c != 0) return c;
      final l = b.level.compareTo(a.level);
      if (l != 0) return l;
      return a.date.compareTo(b.date);
    });
    final top = list.take(keep).toList();
    await Prefs.save(
        Prefs.scores(m, d), jsonEncode([for (final e in top) e.toJson()]));
    final rank = top.indexOf(entry);
    return rank < 0 ? null : rank + 1;
  }
}

/// Partida en curso de cada dificultad, guardada en el dispositivo.
class Runs {
  /// Tipo de juego elegido (clásico si no hay).
  static Future<GameMode> mode() async {
    final p = await Prefs.get();
    return GameMode.fromName(p?.getString(Prefs.mode));
  }

  /// Dificultad elegida (Taquero, la moderada, si no hay).
  static Future<Difficulty> difficulty() async {
    final p = await Prefs.get();
    return Difficulty.fromName(p?.getString(Prefs.difficulty));
  }

  static Future<Map<String, Object?>?> load(GameMode m, Difficulty d) async {
    final p = await Prefs.get();
    final raw = p?.getString(Prefs.run(m, d));
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw);
      return json is Map<String, Object?> ? json : null;
    } catch (_) {
      return null;
    }
  }

  /// Nivel y corazones de la partida guardada, sin repartir tableros (null
  /// si no hay partida).
  static Future<({int level, int hearts})?> summary(
      GameMode m, Difficulty d) async {
    final json = await load(m, d);
    final level = json?['level'], hearts = json?['hearts'];
    if (level is! num || hearts is! num) return null;
    return (level: level.toInt(), hearts: hearts.toInt());
  }

  static Future<void> save(
          GameMode m, Difficulty d, Map<String, Object?> json) =>
      Prefs.save(Prefs.run(m, d), jsonEncode(json));

  static Future<void> clear(GameMode m, Difficulty d) =>
      Prefs.remove(Prefs.run(m, d));
}
