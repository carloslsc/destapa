import 'package:destapa/audio.dart';
import 'package:destapa/difficulty.dart';
import 'package:destapa/modes.dart';
import 'package:destapa/game_screen.dart';
import 'package:destapa/main.dart';
import 'package:destapa/main_menu.dart';
import 'package:destapa/widgets/backgrounds.dart';
import 'package:destapa/widgets/flip_tile.dart';
import 'package:destapa/widgets/game_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    GameAudio.shared = GameAudio(enabled: false);
    SharedPreferences.setMockInitialValues({
      'destapa_tutorial_done': true,
      'destapa_backdrop': 'classic',
      'destapa_difficulty': 'aprendiz',
      'destapa_run_aprendiz': '{"level":3,"total":42,"hearts":2}',
    });
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(500, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const DestapaApp());
    await tester.pump();
    await tester.pump();
  }

  // Partida rápida eligiendo Aprendiz (la dificultad guardada en setUp).
  Future<void> play(WidgetTester tester) async {
    await tester.tap(find.text('Partida rápida'));
    for (var k = 0; k < 8; k++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.text('Aprendiz del barrio').last);
    for (var k = 0; k < 8; k++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  // Los personajes del menú bailan sin parar: el tiempo se avanza a mano.
  Future<void> wait(WidgetTester tester) async {
    for (var k = 0; k < 8; k++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('El juego abre en el menú principal', (tester) async {
    await open(tester);
    expect(find.byType(MainMenu), findsOneWidget);
    for (final b in [
      'Partida rápida',
      'Tipos de juego',
      'Dificultad',
      'Puntajes',
      'Configuración'
    ]) {
      expect(find.text(b), findsOneWidget);
    }
    expect(find.text('Clásico · elige la dificultad'), findsOneWidget);
    expect(find.text('Aprendiz del barrio'), findsOneWidget);
  });

  testWidgets('Continuar regresa a la última partida', (tester) async {
    // Sin haber jugado no hay "Continuar".
    await open(tester);
    expect(find.text('Continuar'), findsNothing);

    // Se juega una partida y se sale: aparece "Continuar" con su estado.
    await play(tester);
    final one = find.byWidgetPredicate((w) => w is FlipTile && w.value == 1);
    await tester.tap(one.first);
    await wait(tester);
    List<int> values() => [
          for (final t in tester.widgetList<FlipTile>(find.byType(FlipTile)))
            t.value
        ];
    final board = values();
    await tester.tap(find.byTooltip('Ajustes'));
    await wait(tester);
    await tester.tap(find.text('Menú principal'));
    await wait(tester);
    expect(find.text('Continuar'), findsOneWidget);
    expect(find.text('Clásico · Aprendiz · Nivel 3'), findsOneWidget);

    // Aunque se cambie la dificultad en el menú, sigue la última partida.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('destapa_difficulty', 'maestro');
    await tester.tap(find.text('Continuar'));
    await wait(tester);
    expect(find.byType(GameScreen), findsOneWidget);
    expect(values(), board);
    expect(
        find.byWidgetPredicate((w) => w is FlipTile && w.open), findsOneWidget);
    expect(prefs.getString('destapa_difficulty'), 'aprendiz');
  });

  testWidgets('Sin dificultad guardada, el panel marca la moderada',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'destapa_tutorial_done': true,
      'destapa_backdrop': 'classic',
    });
    await open(tester);
    await tester.tap(find.text('Partida rápida'));
    await wait(tester);
    final selected = tester
        .widgetList<OptionCard>(find.byType(OptionCard))
        .where((c) => c.selected)
        .map((c) => c.title);
    expect(selected, ['Taquero de esquina']);
    // Aun así hay que elegir: cerrar no entra al juego.
    await tester.tap(find.byTooltip('Cerrar').last);
    await wait(tester);
    expect(find.byType(GameScreen), findsNothing);
  });

  testWidgets('Partida rápida pide la dificultad y dice cómo va cada una',
      (tester) async {
    await open(tester);
    await tester.tap(find.text('Partida rápida'));
    await wait(tester);
    expect(find.text('Elige la dificultad'), findsOneWidget);
    expect(find.text('Vas en el nivel 3 con 2 corazones.'), findsOneWidget);
    expect(find.textContaining('Partida nueva: empiezas sin corazones.'),
        findsOneWidget);

    // Cerrar no entra al juego.
    await tester.tap(find.byTooltip('Cerrar').last);
    await wait(tester);
    expect(find.byType(GameScreen), findsNothing);

    // Elegir otra dificultad la guarda y entra al juego con ella.
    await tester.tap(find.text('Partida rápida'));
    await wait(tester);
    await tester.tap(find.text('Cocinero de fonda'));
    await wait(tester);
    expect(find.byType(GameScreen), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('destapa_difficulty'), 'cocinero');
    expect(prefs.getString('destapa_run_cocinero'), isNotNull);
  });

  testWidgets('Partida rápida entra al juego y la pausa regresa al menú',
      (tester) async {
    await open(tester);
    await play(tester);
    expect(find.byType(GameScreen), findsOneWidget);
    // Nivel guardado.
    expect(
        tester.widget<Text>(find.byKey(const ValueKey('marcador-Nivel'))).data,
        '3');

    await tester.tap(find.byTooltip('Ajustes'));
    await wait(tester);
    await tester.tap(find.text('Menú principal'));
    await wait(tester);
    expect(find.byType(GameScreen), findsNothing);
    expect(find.text('Partida rápida'), findsOneWidget);
  });

  testWidgets('Salir a media ronda guarda el tablero', (tester) async {
    await open(tester);
    await play(tester);
    List<int> values() => [
          for (final t in tester.widgetList<FlipTile>(find.byType(FlipTile)))
            t.value
        ];
    final board = values();
    final one = find.byWidgetPredicate((w) => w is FlipTile && w.value == 1);
    await tester.tap(one.first);
    await wait(tester);

    await tester.tap(find.byTooltip('Ajustes'));
    await wait(tester);
    await tester.tap(find.text('Menú principal'));
    await wait(tester);
    expect(find.byType(GameScreen), findsNothing);

    // Al volver, el mismo tablero con la misma olla destapada.
    await play(tester);
    expect(values(), board);
    expect(
        find.byWidgetPredicate((w) => w is FlipTile && w.open), findsOneWidget);
  });

  testWidgets('Tipos de juego y dificultad', (tester) async {
    await open(tester);
    await tester.tap(find.text('Tipos de juego'));
    await wait(tester);
    // Cada tipo con su explicación.
    for (final m in GameMode.values) {
      expect(find.text(m.explain), findsOneWidget);
    }
    await tester.tap(find.text('Contrarreloj'));
    await wait(tester);
    var prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('destapa_mode'), 'contrarreloj');
    expect(find.text('Contrarreloj · elige la dificultad'), findsOneWidget);

    await tester.tap(find.text('Dificultad'));
    await wait(tester);
    for (final d in Difficulty.values) {
      expect(find.text(d.title), findsWidgets);
    }
    await tester.tap(find.text('Maestro del sazón'));
    await wait(tester);
    prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('destapa_difficulty'), 'maestro');
    // El botón muestra la dificultad elegida.
    expect(find.text('Maestro del sazón'), findsOneWidget);
  });

  testWidgets('Contrarreloj: el reloj corre y se detiene en la pausa',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'destapa_tutorial_done': true,
      'destapa_backdrop': 'classic',
      'destapa_mode': 'contrarreloj',
    });
    await open(tester);
    await play(tester);
    expect(find.byType(GameScreen), findsOneWidget);
    int seconds() => int.parse(tester
        .widget<Text>(find.byKey(const ValueKey('reloj')))
        .data!
        .split(' ')
        .first);
    final start = seconds();
    expect(start, greaterThanOrEqualTo(15));
    for (var k = 0; k < 30; k++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(seconds(), lessThan(start));

    // En la pausa no corre.
    await tester.tap(find.byTooltip('Ajustes'));
    await wait(tester);
    final paused = seconds();
    for (var k = 0; k < 30; k++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(seconds(), paused);
    await tester.tap(find.text('Continuar'));
    await wait(tester);

    // Se guarda en su propia partida.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('destapa_run_contrarreloj_aprendiz'), isNotNull);
    expect(prefs.getString('destapa_last_mode'), 'contrarreloj');
  });

  testWidgets('Puntajes muestra los mejores por dificultad', (tester) async {
    SharedPreferences.setMockInitialValues({
      'destapa_tutorial_done': true,
      'destapa_backdrop': 'classic',
      'destapa_difficulty': 'aprendiz',
      'destapa_scores_aprendiz':
          '[{"score":12345,"level":20,"finished":true,"date":0},'
              '{"score":80,"level":7,"finished":false,"date":0}]',
    });
    await open(tester);
    await tester.tap(find.text('Puntajes'));
    await wait(tester);
    expect(find.text('Mejores puntajes'), findsOneWidget);
    expect(find.text('12,345'), findsOneWidget);
    expect(find.textContaining('¡Partida completa!'), findsOneWidget);
    expect(find.textContaining('Nivel 7'), findsOneWidget);

    await tester.tap(find.byTooltip('Dificultad siguiente'));
    await wait(tester);
    expect(find.text('Taquero de esquina'), findsOneWidget);
    expect(find.textContaining('Aún no hay puntajes'), findsOneWidget);
  });

  testWidgets('Configuración tiene el audio y lo guarda', (tester) async {
    await open(tester);
    await tester.tap(find.text('Configuración'));
    await wait(tester);
    expect(find.text('Música'), findsOneWidget);
    expect(find.text('Efectos'), findsOneWidget);

    await tester.tap(find.byTooltip('Tema anterior'));
    await tester.pump();
    expect(GameAudio.shared.track, MusicTrack.vals);
    await tester.tap(find.text('Silenciar todo'));
    await tester.pump();
    expect(GameAudio.shared.muted, isTrue);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('destapa_music_track'), 'vals');
    expect(prefs.getBool('destapa_muted'), isTrue);

    await tester.tap(find.text('Listo'));
    await wait(tester);
    // La bocina del menú muestra el silencio.
    expect(find.byTooltip('Activar sonido'), findsOneWidget);
  });

  testWidgets('Configuración también cambia el fondo y abre ayuda y tutorial',
      (tester) async {
    await open(tester);
    await tester.tap(find.text('Configuración'));
    await wait(tester);
    for (final o in ['Fondo de pantalla', 'Cómo se juega', 'Ver tutorial']) {
      expect(find.text(o), findsOneWidget);
    }

    // Fondo: se elige, se guarda y el menú lo usa.
    await tester.tap(find.text('Fondo de pantalla'));
    await wait(tester);
    expect(find.text('Fondo del juego'), findsOneWidget);
    await tester.tap(find.text('Talavera'));
    await wait(tester);
    expect(find.text('Fondo del juego'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('destapa_backdrop'), 'talavera');
    expect(
        tester.widget<GameBackground>(find.byType(GameBackground).first).style,
        GameBackdrop.talavera);

    // Cómo se juega.
    await tester.tap(find.text('Cómo se juega'));
    await wait(tester);
    await tester.tap(find.text('Entendido'));
    await wait(tester);

    // Ver tutorial: entra al juego en el tutorial, aunque ya se había visto.
    await tester.tap(find.text('Ver tutorial'));
    await wait(tester);
    expect(find.byType(GameScreen), findsOneWidget);
    expect(find.textContaining('Paso 1/'), findsOneWidget);
  });

  testWidgets('Al perder, se anota el puntaje y el tablero lleva al menú',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'destapa_tutorial_done': true,
      'destapa_backdrop': 'classic',
      'destapa_difficulty': 'maestro',
    });
    await open(tester);
    await tester.tap(find.text('Partida rápida'));
    await wait(tester);
    await tester.tap(find.text('Maestro del sazón').last);
    await wait(tester);
    final chile = find.byWidgetPredicate((w) => w is FlipTile && w.value == 0);
    await tester.tap(chile.first);
    for (var k = 0; k < 30; k++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Nueva partida'), findsOneWidget);
    expect(find.text('Menú principal'), findsOneWidget);
    expect(find.text('Puntajes'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('destapa_scores_maestro'), isNotNull);
    expect(prefs.getString('destapa_run_maestro'), isNull);

    // Viendo el tablero, los botones quedan en la barra de abajo, dentro de la
    // pantalla.
    await tester.tap(find.text('Ver el tablero'));
    await wait(tester);
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    for (final f in [
      find.text('Nueva partida'),
      find.byTooltip('Menú principal')
    ]) {
      expect(f, findsOneWidget);
      expect(tester.getRect(f).bottom, lessThanOrEqualTo(screen.height));
    }
    await tester.tap(find.byTooltip('Menú principal'));
    await wait(tester);
    expect(find.byType(GameScreen), findsNothing);
    expect(find.text('Partida rápida'), findsOneWidget);
    expect(find.text('Continuar'), findsNothing); // la partida terminó
  });
}
