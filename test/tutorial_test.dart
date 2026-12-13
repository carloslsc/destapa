import 'dart:convert';

import 'package:destapa/audio.dart';
import 'package:destapa/game_logic.dart';
import 'package:destapa/game_screen.dart';
import 'package:destapa/tutorial.dart';
import 'package:destapa/widgets/flip_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    GameAudio.shared = GameAudio(enabled: false);
  });

  group('Lógica del tutorial', () {
    test('El tablero del nivel 0 siempre es el mismo', () {
      final g = Game()..startTutorial();
      expect(g.level, 0);
      expect(g.board, kTutorialBoard);
      g.newRound();
      expect(g.board, kTutorialBoard);
    });

    test('Un chile no termina la ronda y el sazón no cuenta', () {
      final g = Game()
        ..level = 3
        ..total = 50
        ..newRound()
        ..startTutorial();
      expect(g.flip(10), 0);
      expect(g.playing, isTrue);
      expect(g.message, contains('Intenta en otro lado'));
      for (final i in [6, 12, 19]) {
        g.flip(i);
      }
      expect(g.status, RoundStatus.won);
      expect(g.total, 50);
      expect(g.nextLevel, 3); // regresa al nivel que tenía
      g.endTutorial();
      expect(g.level, 3);
      expect(g.tutorial, isFalse);
    });

    test('Cada paso que pide destapar algo se puede cumplir', () {
      final g = Game()..startTutorial();
      for (final step in kTutorialSteps) {
        for (final i in step.need) {
          if (step.goal == TutorialGoal.open) {
            expect(step.allowsTap(i), isTrue);
            expect(kTutorialBoard[i], isNot(0), reason: 'olla $i es chile');
            g.flip(i);
          }
          if (step.goal == TutorialGoal.markChile) {
            expect(kTutorialBoard[i], 0);
            g.toggleMemo(i, Mark.bomb);
          }
        }
        if (step.goal == TutorialGoal.open ||
            step.goal == TutorialGoal.markChile) {
          expect(step.done(g), isTrue, reason: step.text);
        }
      }
      expect(g.playing, isTrue); // falta el último elote
    });
  });

  testWidgets('Con nivel guardado pero sin tutorial, también sale',
      (tester) async {
    tester.view.physicalSize = const Size(500, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'destapa_difficulty': 'aprendiz',
      'destapa_run_aprendiz': '{"level":3,"total":40,"hearts":2}',
      'destapa_backdrop': 'classic'
    });
    await tester.pumpWidget(const MaterialApp(home: GameScreen()));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('Paso 1/'), findsOneWidget);
    await tester.tap(find.text('Saltar tutorial'));
    await tester.pump();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('destapa_tutorial_done'), isTrue);
    // Regresa a su partida.
    expect(jsonDecode(prefs.getString('destapa_run_aprendiz')!)['level'], 3);
    expect(find.textContaining('Paso '), findsNothing);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('La primera vez se juega el tutorial completo', (tester) async {
    tester.view.physicalSize = const Size(500, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'destapa_backdrop': 'classic'});
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(const MaterialApp(home: GameScreen()));
    await tester.pump();
    await tester.pump();

    Finder tile(int i) => find.byWidgetPredicate((w) =>
        w is FlipTile && (w.key! as ValueKey<String>).value.endsWith('-$i'));
    bool isOpen(int i) => tester.widget<FlipTile>(tile(i)).open;
    Future<void> settle() async {
      for (var k = 0; k < 20; k++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> next() async {
      await tester.tap(find.text('Siguiente'));
      await tester.pump();
    }

    expect(find.textContaining('Paso 1/'), findsOneWidget);

    // Mientras se lee un mensaje no se puede tocar nada fuera de la tarjeta.
    await tester.tap(find.byTooltip('Ajustes'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('Fondo de pantalla'), findsNothing);

    await next(); // ingredientes
    await next(); // la pista
    await next(); // fila segura

    // Fuera de lo que pide el paso, las ollas no se destapan.
    await tester.tap(tile(12));
    await tester.pump();
    expect(isOpen(12), isFalse);

    await tester.tap(tile(0));
    await settle();
    expect(find.textContaining('puros frijoles'), findsOneWidget);
    await next();

    for (final i in [2, 7, 12, 17, 22]) {
      await tester.tap(tile(i));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await settle();
    expect(find.textContaining('orillas'), findsOneWidget);
    await next();

    for (final i in [10, 14]) {
      await tester.longPress(tile(i));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Nota: posible chile'));
      await tester.pumpAndSettle();
    }
    await settle();

    for (final i in [11, 13]) {
      await tester.tap(tile(i));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await settle();

    await tester.tap(tile(6));
    await settle();
    expect(find.textContaining('practicando'), findsOneWidget);
    await next();

    // Paso libre: un chile solo avisa "Intenta en otro lado".
    await tester.tap(tile(10));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('¡Intenta en otro lado!'), findsOneWidget);
    expect(find.textContaining('Te falta un elote'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));

    await tester.tap(tile(19));
    for (var k = 0; k < 4; k++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('Empezar nivel 1'), findsOneWidget);

    await tester.tap(find.text('Empezar nivel 1'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('Paso '), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('destapa_tutorial_done'), isTrue);
    // Sin dificultad guardada se juega en la moderada.
    final run = jsonDecode(prefs.getString('destapa_run_taquero')!);
    expect(run['level'], 1);
    expect(run['total'], 0);
    await tester.pump(const Duration(seconds: 2));
    semantics.dispose();
  });
}
