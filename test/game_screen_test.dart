import 'package:destapa/audio.dart';
import 'package:destapa/game_logic.dart';
import 'package:destapa/game_screen.dart';
import 'package:destapa/widgets/backgrounds.dart';
import 'package:destapa/widgets/flip_tile.dart';
import 'package:destapa/widgets/lid_burst.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    GameAudio.shared = GameAudio(enabled: false);
    // Sin tutorial: estas pruebas usan tableros normales.
    // Fondo clásico: los animados nunca "se asientan" en pumpAndSettle.
    SharedPreferences.setMockInitialValues(
        {'destapa_tutorial_done': true, 'destapa_backdrop': 'classic'});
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

    // Después de la sacudida sale el letrero de nivel fallido.
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('¡Nivel fallido!'), findsOneWidget);

    // El letrero se queda, con el botón para jugar otra vez.
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('¡Nivel fallido!'), findsOneWidget);
    expect(find.text('Jugar otra vez'), findsOneWidget);
    await tester.tap(find.text('Jugar otra vez'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('¡Nivel fallido!'), findsNothing);
    expect(
        find.byWidgetPredicate((w) => w is FlipTile && w.open), findsNothing);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('"Ver el mapa" quita el letrero y deja el botón abajo',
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
    expect(find.text('Ver el mapa'), findsOneWidget);

    await tester.tap(find.text('Ver el mapa'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('¡Nivel fallido!'), findsNothing);
    expect(find.text('Ver el mapa'), findsNothing);
    // Todo el tablero queda destapado y el botón para seguir, abajo.
    expect(
        find.byWidgetPredicate((w) => w is FlipTile && !w.open), findsNothing);
    expect(find.text('Jugar otra vez'), findsOneWidget);

    await tester.tap(find.text('Jugar otra vez'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('Jugar otra vez'), findsNothing);
    expect(
        find.byWidgetPredicate((w) => w is FlipTile && w.open), findsNothing);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('Al ganar el nivel aparece "¡Nivel completado!"', (tester) async {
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
      expect(find.text('¡Nivel completado!'), findsNothing);
      await tester.tap(prize.first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
    }

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('¡Nivel completado!'), findsOneWidget);

    // El letrero se queda, con el botón al siguiente nivel.
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('¡Nivel completado!'), findsOneWidget);
    expect(find.text('Siguiente nivel'), findsOneWidget);
    await tester.tap(find.text('Siguiente nivel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('¡Nivel completado!'), findsNothing);
    expect(find.text('2'), findsWidgets); // nivel 2 en el marcador
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('El botón de empezar desde el nivel 1 pide confirmación',
      (tester) async {
    tester.view.physicalSize = const Size(500, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'destapa_level': 4,
      'destapa_total': 120,
      'destapa_tutorial_done': true,
      'destapa_backdrop': 'classic',
    });

    await tester.pumpWidget(const MaterialApp(home: GameScreen()));
    await tester.pump();
    await tester.pump();

    Future<void> openRestart() async {
      await tester.tap(find.byTooltip('Ajustes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Empezar desde cero'));
      await tester.pumpAndSettle();
    }

    // Cancelar no cambia nada.
    await openRestart();
    expect(find.text('¿Empezar desde el nivel 1?'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    var prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('destapa_level'), 4);

    // Confirmar regresa al nivel 1 y borra el sazón total.
    await openRestart();
    await tester.tap(find.text('Empezar de cero'));
    await tester.pumpAndSettle();
    prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('destapa_level'), 1);
    expect(prefs.getInt('destapa_total'), 0);

    // Sin progreso, la opción queda desactivada.
    await tester.tap(find.byTooltip('Ajustes'));
    await tester.pumpAndSettle();
    final tile = tester.widget<ListTile>(find.ancestor(
        of: find.text('Empezar desde cero'), matching: find.byType(ListTile)));
    expect(tile.enabled, isFalse);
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

  test('El fondo predeterminado es el papel picado', () {
    expect(GameBackdropInfo.fromName(null), GameBackdrop.papelPicado);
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
    final expected =
        Offset((b % 5 - a % 5).toDouble(), (b ~/ 5 - a ~/ 5).toDouble());
    expect(look.dx, closeTo(expected.dx / expected.distance, 1e-9));
    expect(look.dy, closeTo(expected.dy / expected.distance, 1e-9));

    // Al rato regresan a ver al frente.
    await tester.pump(lookAtDuration);
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.widget<FlipTile>(tile(a)).look, Offset.zero);
    await tester.pump(const Duration(seconds: 2));
  });
}
