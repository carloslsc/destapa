import 'package:destapa/audio.dart';
import 'package:destapa/game_screen.dart';
import 'package:destapa/main.dart';
import 'package:destapa/main_menu.dart';
import 'package:destapa/widgets/backgrounds.dart';
import 'package:destapa/widgets/flip_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    GameAudio.shared = GameAudio(enabled: false);
    SharedPreferences.setMockInitialValues({
      'destapa_tutorial_done': true,
      'destapa_backdrop': 'classic',
      'destapa_level': 3,
      'destapa_total': 42,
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
      'Configuración'
    ]) {
      expect(find.text(b), findsOneWidget);
    }
    expect(find.text('Nivel 3 · Sazón total 42'), findsOneWidget);
  });

  testWidgets('Partida rápida entra al juego y la pausa regresa al menú',
      (tester) async {
    await open(tester);
    await tester.tap(find.text('Partida rápida'));
    await wait(tester);
    expect(find.byType(GameScreen), findsOneWidget);
    expect(find.text('3'), findsWidgets); // nivel guardado

    await tester.tap(find.byTooltip('Ajustes'));
    await wait(tester);
    await tester.tap(find.text('Menú principal'));
    await wait(tester);
    expect(find.byType(GameScreen), findsNothing);
    expect(find.text('Partida rápida'), findsOneWidget);
  });

  testWidgets('Salir a media ronda pide confirmación', (tester) async {
    await open(tester);
    await tester.tap(find.text('Partida rápida'));
    await wait(tester);
    final one = find.byWidgetPredicate((w) => w is FlipTile && w.value == 1);
    await tester.tap(one.first);
    await wait(tester);

    await tester.tap(find.byTooltip('Ajustes'));
    await wait(tester);
    await tester.tap(find.text('Menú principal'));
    await wait(tester);
    expect(find.text('¿Salir?'), findsOneWidget);
    await tester.tap(find.text('Seguir jugando'));
    await wait(tester);
    expect(find.byType(GameScreen), findsOneWidget);

    await tester.tap(find.byTooltip('Ajustes'));
    await wait(tester);
    await tester.tap(find.text('Menú principal'));
    await wait(tester);
    await tester.tap(find.text('Salir al menú'));
    await wait(tester);
    expect(find.byType(GameScreen), findsNothing);
  });

  testWidgets('Tipos de juego y dificultad dejan el espacio listo',
      (tester) async {
    await open(tester);
    await tester.tap(find.text('Tipos de juego'));
    await wait(tester);
    expect(find.text('Clásico'), findsOneWidget);
    expect(find.text('Próximamente'), findsOneWidget);
    await tester.tap(find.text('Listo'));
    await wait(tester);

    await tester.tap(find.text('Dificultad'));
    await wait(tester);
    expect(find.text('Normal'), findsOneWidget);
    expect(find.text('Próximamente'), findsOneWidget);
    await tester.tap(find.byTooltip('Cerrar').last);
    await wait(tester);
    expect(find.text('Normal'), findsNothing);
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

  testWidgets('Al fallar, el letrero y el mapa llevan al menú principal',
      (tester) async {
    await open(tester);
    await tester.tap(find.text('Partida rápida'));
    await wait(tester);
    final chile = find.byWidgetPredicate((w) => w is FlipTile && w.value == 0);
    await tester.tap(chile.first);
    for (var k = 0; k < 30; k++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Jugar otra vez'), findsOneWidget);
    expect(find.text('Menú principal'), findsOneWidget);

    // Viendo el mapa, los botones quedan en la barra de abajo, dentro de la
    // pantalla.
    await tester.tap(find.text('Ver el mapa'));
    await wait(tester);
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    for (final f in [
      find.text('Jugar otra vez'),
      find.byTooltip('Menú principal')
    ]) {
      expect(f, findsOneWidget);
      expect(tester.getRect(f).bottom, lessThanOrEqualTo(screen.height));
    }
    await tester.tap(find.byTooltip('Menú principal'));
    await wait(tester);
    expect(find.byType(GameScreen), findsNothing);
    expect(find.text('Partida rápida'), findsOneWidget);
  });
}
