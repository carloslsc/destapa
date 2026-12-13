import 'dart:convert';
import 'dart:math';

import 'package:destapa/audio.dart';
import 'package:destapa/game_logic.dart';
import 'package:destapa/game_screen.dart';
import 'package:destapa/widgets/backgrounds.dart';
import 'package:destapa/widgets/flip_tile.dart';
import 'package:destapa/widgets/game_ui.dart';
import 'package:destapa/widgets/lid_burst.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    GameAudio.shared = GameAudio(enabled: false);
    // Sin tutorial: estas pruebas usan tableros normales.
    // Fondo clásico: los animados nunca "se asientan" en pumpAndSettle.
    // Maestro del sazón: sin corazones, el primer chile termina la partida.
    SharedPreferences.setMockInitialValues({
      'destapa_tutorial_done': true,
      'destapa_backdrop': 'classic',
      'destapa_difficulty': 'maestro',
    });
  });

  testWidgets('Al tocar un chile la tapa vuela aunque el tablero se sacuda',
      (tester) async {
    tester.view.physicalSize = const Size(500, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: GameScreen()));
    await tester.pump(); // carga del nivel guardado
    await tester.pump();

    final chile = find.byWidgetPredicate((w) => w is FlipTile && w.value == 0);
    expect(chile, findsWidgets);
    await tester.tap(chile.first);

    // La sacudida empieza a los 40 ms; la tapa debe seguir volando después.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    for (var k = 0; k < 20; k++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.byType(LidBurst), findsOneWidget);

    // Después de la sacudida sale el letrero de fin de partida.
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('¡Sin corazones!'), findsOneWidget);

    // El letrero se queda, con el botón para una partida nueva.
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('¡Sin corazones!'), findsOneWidget);
    expect(find.text('Nueva partida'), findsOneWidget);
    await tester.tap(find.text('Nueva partida'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('¡Sin corazones!'), findsNothing);
    expect(
        find.byWidgetPredicate((w) => w is FlipTile && w.open), findsNothing);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('"Ver el tablero" quita el letrero y deja el botón abajo',
      (tester) async {
    tester.view.physicalSize = const Size(500, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: GameScreen()));
    await tester.pump();
    await tester.pump();

    final chile = find.byWidgetPredicate((w) => w is FlipTile && w.value == 0);
    await tester.tap(chile.first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600)); // sale el letrero
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('Ver el tablero'), findsOneWidget);

    await tester.tap(find.text('Ver el tablero'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('¡Sin corazones!'), findsNothing);
    expect(find.text('Ver el tablero'), findsNothing);
    // Todo el tablero queda destapado y el botón para seguir, abajo.
    expect(
        find.byWidgetPredicate((w) => w is FlipTile && !w.open), findsNothing);
    expect(find.text('Nueva partida'), findsOneWidget);

    await tester.tap(find.text('Nueva partida'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('Nueva partida'), findsNothing);
    expect(
        find.byWidgetPredicate((w) => w is FlipTile && w.open), findsNothing);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('Al superar el nivel aparece "¡Nivel superado!"', (tester) async {
    tester.view.physicalSize = const Size(500, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: GameScreen()));
    await tester.pump();
    await tester.pump();

    // Destapa todos los elotes y aguacates (2 y 3).
    final prize =
        find.byWidgetPredicate((w) => w is FlipTile && w.value >= 2 && !w.open);
    while (prize.evaluate().isNotEmpty) {
      expect(find.text('¡Nivel superado!'), findsNothing);
      await tester.tap(prize.first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
    }

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('¡Nivel superado!'), findsOneWidget);

    // El letrero se queda, con el botón al siguiente nivel.
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('¡Nivel superado!'), findsOneWidget);
    expect(find.text('Siguiente nivel'), findsOneWidget);
    await tester.tap(find.text('Siguiente nivel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('¡Nivel superado!'), findsNothing);
    // Nivel 2 en el marcador.
    expect(
        tester.widget<Text>(find.byKey(const ValueKey('marcador-Nivel'))).data,
        '2');
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('"Nueva partida" en la pausa pide confirmación', (tester) async {
    tester.view.physicalSize = const Size(500, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'destapa_difficulty': 'aprendiz',
      'destapa_run_aprendiz': '{"level":4,"total":120,"hearts":1}',
      'destapa_tutorial_done': true,
      'destapa_backdrop': 'classic',
    });

    await tester.pumpWidget(const MaterialApp(home: GameScreen()));
    await tester.pump();
    await tester.pump();
    expect(
        tester.widget<Text>(find.byKey(const ValueKey('marcador-Nivel'))).data,
        '4');

    Future<void> openRestart() async {
      await tester.tap(find.byTooltip('Ajustes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nueva partida'));
      await tester.pumpAndSettle();
    }

    Future<Map<String, dynamic>> run() async {
      final prefs = await SharedPreferences.getInstance();
      return jsonDecode(prefs.getString('destapa_run_aprendiz')!);
    }

    // Cancelar no cambia nada.
    await openRestart();
    expect(find.text('¿Dejar esta partida?'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect((await run())['level'], 4);

    // Confirmar regresa al nivel 1, sin sazón y con los corazones iniciales.
    await openRestart();
    await tester.tap(find.text('Empezar de nuevo'));
    await tester.pumpAndSettle();
    final fresh = await run();
    expect(fresh['level'], 1);
    expect(fresh['total'], 0);
    expect(fresh['hearts'], 2);

    // Sin progreso, la opción queda desactivada.
    await tester.tap(find.byTooltip('Ajustes'));
    await tester.pumpAndSettle();
    final button = tester.widget<ChunkyButton>(find.ancestor(
        of: find.text('Nueva partida'), matching: find.byType(ChunkyButton)));
    expect(button.onPressed, isNull);
  });

  testWidgets('Al ganar un corazón sale al centro y vuela a su lugar',
      (tester) async {
    tester.view.physicalSize = const Size(500, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // Aprendiz gana un corazón al superar el nivel 3.
    SharedPreferences.setMockInitialValues({
      'destapa_tutorial_done': true,
      'destapa_backdrop': 'classic',
      'destapa_difficulty': 'aprendiz',
      'destapa_run_aprendiz': '{"level":3,"total":10,"hearts":2}',
    });
    await tester.pumpWidget(const MaterialApp(home: GameScreen()));
    await tester.pump();
    await tester.pump();
    Finder full() => find.byIcon(Icons.favorite_rounded);
    expect(full(), findsNWidgets(2));

    final prize =
        find.byWidgetPredicate((w) => w is FlipTile && w.value >= 2 && !w.open);
    while (prize.evaluate().isNotEmpty) {
      await tester.tap(prize.first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
    }
    for (var k = 0; k < 15; k++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // El letrero con contorno son dos textos encimados.
    expect(find.text('¡Ganaste un corazón más!'), findsWidgets);
    expect(find.text('¡Nivel superado!'), findsNothing);

    // Al llegar a su lugar ya son 3 y sale el letrero del nivel.
    for (var k = 0; k < 25; k++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('¡Ganaste un corazón más!'), findsNothing);
    expect(full(), findsNWidgets(3));
    expect(find.text('¡Nivel superado!'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Con corazones, un chile quita uno y se sigue en el tablero',
      (tester) async {
    tester.view.physicalSize = const Size(500, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'destapa_tutorial_done': true,
      'destapa_difficulty': 'aprendiz',
      'destapa_backdrop': 'classic',
    });

    await tester.pumpWidget(const MaterialApp(home: GameScreen()));
    await tester.pump();
    await tester.pump();
    Finder full() => find.byIcon(Icons.favorite_rounded);
    expect(full(), findsNWidgets(2)); // Aprendiz empieza con 2

    final chile = find.byWidgetPredicate((w) => w is FlipTile && w.value == 0);
    await tester.tap(chile.first);
    await tester.pump();
    for (var k = 0; k < 10; k++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('¡Enchilado!'), findsOneWidget);
    expect(full(), findsNWidgets(1));
    // El letrero se va solo y el tablero sigue tapado.
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('¡Enchilado!'), findsNothing);
    expect(
        find.byWidgetPredicate((w) => w is FlipTile && !w.open), findsWidgets);

    // Se guarda con el tablero: al volver sigue igual.
    final prefs = await SharedPreferences.getInstance();
    final run = jsonDecode(prefs.getString('destapa_run_aprendiz')!);
    expect(run['hearts'], 1);
    expect((run['hits'] as List).length, 1);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('El menú de notas muestra ingredientes y se cierra al elegir',
      (tester) async {
    tester.view.physicalSize = const Size(500, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(const MaterialApp(home: GameScreen()));
    await tester.pump();
    await tester.pump();

    final tile = find.byWidgetPredicate((w) => w is FlipTile && !w.open);
    await tester.longPress(tile.first);
    await tester.pumpAndSettle();

    // Botones con ingredientes (no números).
    for (final label in [
      'Nota: posible chile',
      'Nota: posible frijol (vale 1)',
      'Nota: posible elote (vale 2)',
      'Nota: posible aguacate (vale 3)',
    ]) {
      expect(find.bySemanticsLabel(label), findsOneWidget);
    }

    await tester.tap(find.bySemanticsLabel('Nota: posible aguacate (vale 3)'));
    await tester.pumpAndSettle();

    // El menú se cerró y la nota quedó en la olla.
    expect(find.bySemanticsLabel('Nota: posible chile'), findsNothing);
    expect(tester.widget<FlipTile>(tile.first).marks, contains(Mark.three));
    semantics.dispose();
  });

  test('Predeterminados: fondo de agave y dificultad moderada', () {
    expect(GameBackdropInfo.fromName(null), GameBackdrop.agave);
    expect(Difficulty.fromName(null), Difficulty.taquero);
  });

  testWidgets('Desde ajustes se elige el fondo y se guarda', (tester) async {
    tester.view.physicalSize = const Size(500, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: GameScreen()));
    await tester.pump();
    await tester.pump();

    await tester.tap(find.byTooltip('Ajustes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fondo de pantalla'));
    await tester.pumpAndSettle();
    expect(find.text('Fondo del juego'), findsOneWidget);
    for (final b in GameBackdrop.values) {
      expect(find.text(b.title), findsOneWidget);
    }

    await tester.tap(find.text('Talavera'));
    // El fondo animado nunca "se asienta": se avanza el tiempo a mano.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('destapa_backdrop'), 'talavera');
    expect(find.text('Fondo del juego'), findsNothing);
    expect(tester.widget<GameBackground>(find.byType(GameBackground)).style,
        GameBackdrop.talavera);
  });

  testWidgets('Con "reducir movimiento" el fondo se queda quieto',
      (tester) async {
    tester.view.physicalSize = const Size(500, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(
        {'destapa_backdrop': 'lluvia', 'destapa_tutorial_done': true});

    await tester.pumpWidget(const MediaQuery(
      data: MediaQueryData(disableAnimations: true, size: Size(500, 1400)),
      child: MaterialApp(home: GameScreen()),
    ));
    await tester.pump();
    await tester.pump();
    expect(tester.widget<GameBackground>(find.byType(GameBackground)).style,
        GameBackdrop.lluvia);
    // Sin animaciones pendientes: el fondo no pide cuadros nuevos.
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('Los personajes destapados voltean a ver la olla tocada',
      (tester) async {
    tester.view.physicalSize = const Size(500, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: GameScreen()));
    await tester.pump();
    await tester.pump();

    int indexOf(FlipTile t) =>
        int.parse((t.key! as ValueKey<String>).value.split('-').last);
    final ones = tester
        .widgetList<FlipTile>(
            find.byWidgetPredicate((w) => w is FlipTile && w.value == 1))
        .map(indexOf)
        .toList();
    expect(ones.length, greaterThanOrEqualTo(2));
    final a = ones.first, b = ones.last;
    Finder tile(int i) => find.byWidgetPredicate((w) =>
        w is FlipTile && (w.key! as ValueKey<String>).value.endsWith('-$i'));

    await tester.tap(tile(a));
    await tester.pump(const Duration(milliseconds: 50));
    // La olla recién tocada mira al frente.
    expect(tester.widget<FlipTile>(tile(a)).look, Offset.zero);

    await tester.tap(tile(b));
    await tester.pump(const Duration(milliseconds: 50));
    final look = tester.widget<FlipTile>(tile(a)).look;
    final n = sqrt(tester.widgetList(find.byType(FlipTile)).length).round();
    final expected =
        Offset((b % n - a % n).toDouble(), (b ~/ n - a ~/ n).toDouble());
    expect(look.dx, closeTo(expected.dx / expected.distance, 1e-9));
    expect(look.dy, closeTo(expected.dy / expected.distance, 1e-9));

    // Al rato regresan a ver al frente.
    await tester.pump(lookAtDuration);
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.widget<FlipTile>(tile(a)).look, Offset.zero);
    await tester.pump(const Duration(seconds: 2));
  });
}
