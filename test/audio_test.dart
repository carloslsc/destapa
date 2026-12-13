import 'package:destapa/audio.dart';
import 'package:destapa/game_screen.dart';
import 'package:destapa/widgets/flip_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Anota los sonidos en lugar de tocarlos.
class _Recorder extends GameAudio {
  _Recorder() : super(enabled: false);
  final played = <Sfx>[];
  int musicCalls = 0;

  @override
  void play(Sfx s, {Duration delay = Duration.zero}) {
    if (!muted && sfxVolume > 0) played.add(s);
  }

  @override
  void ensureMusic() => musicCalls++;

  @override
  void userGesture() => musicCalls++;
}

void main() {
  late _Recorder audio;
  setUp(() {
    SharedPreferences.setMockInitialValues(
        {'destapa_tutorial_done': true, 'destapa_backdrop': 'classic'});
    GameAudio.shared = audio = _Recorder();
  });

  Future<void> start(WidgetTester tester) async {
    tester.view.physicalSize = const Size(500, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: GameScreen()));
    await tester.pump();
    await tester.pump();
  }

  test('Valores por defecto: música 5 %, efectos 10 %, Son de la tarde', () {
    final a = GameAudio(enabled: false);
    expect(a.musicVolume, 0.05);
    expect(a.sfxVolume, 0.10);
    expect(a.track, MusicTrack.son);
    expect(MusicTrack.fromName(null), MusicTrack.son);
  });

  testWidgets('La música empieza al abrir el juego, sin esperar un toque',
      (tester) async {
    await start(tester);
    expect(audio.musicCalls, greaterThan(0));
  });

  test('Cada ingrediente y el chile tienen su sonido', () {
    expect({for (var v = 0; v <= 3; v++) GameAudio.ingredient(v)},
        {Sfx.chile, Sfx.frijol, Sfx.elote, Sfx.aguacate});
  });

  testWidgets('Destapar un ingrediente o un chile suena distinto',
      (tester) async {
    await start(tester);
    final one = find.byWidgetPredicate((w) => w is FlipTile && w.value == 1);
    await tester.tap(one.first);
    await tester.pump(const Duration(milliseconds: 50));
    expect(audio.played.first, Sfx.frijol);
    expect(audio.musicCalls, greaterThan(0)); // el toque arranca la música

    final chile = find.byWidgetPredicate((w) => w is FlipTile && w.value == 0);
    await tester.tap(chile.first);
    await tester.pump(const Duration(milliseconds: 50));
    expect(audio.played.last, Sfx.chile);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('Anotar suena al abrir el menú y lápiz al elegir',
      (tester) async {
    tester.view.physicalSize = const Size(500, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(const MaterialApp(home: GameScreen()));
    await tester.pump();
    await tester.pump();
    final closed = find.byWidgetPredicate((w) => w is FlipTile && !w.open);
    await tester.longPress(closed.first);
    await tester.pumpAndSettle();
    expect(audio.played, [Sfx.nota]);
    await tester.tap(find.bySemanticsLabel('Nota: posible chile'));
    await tester.pumpAndSettle();
    expect(audio.played, [Sfx.nota, Sfx.lapiz]);
    semantics.dispose();
  });

  testWidgets('El botón de bocina silencia todo y lo guarda', (tester) async {
    await start(tester);
    await tester.tap(find.byTooltip('Silenciar'));
    await tester.pump();
    expect(audio.muted, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('destapa_muted'), isTrue);

    // Silenciado no suena nada.
    final one = find.byWidgetPredicate((w) => w is FlipTile && w.value == 1);
    await tester.tap(one.first);
    await tester.pump(const Duration(milliseconds: 50));
    expect(audio.played, isEmpty);

    await tester.tap(find.byTooltip('Activar sonido'));
    await tester.pump();
    expect(audio.muted, isFalse);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('En la pausa se cambia la música y el volumen', (tester) async {
    await start(tester);
    await tester.tap(find.byTooltip('Ajustes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Audio'));
    await tester.pumpAndSettle();

    // Son de la tarde → Bolero de sobremesa.
    expect(find.text(MusicTrack.son.title), findsOneWidget);
    await tester.tap(find.byTooltip('Tema siguiente'));
    await tester.pump();
    expect(audio.track, MusicTrack.bolero);
    expect(find.text(MusicTrack.bolero.title), findsOneWidget);

    // Volumen de la música al mínimo.
    final music = find.byType(Slider).first;
    await tester.drag(music, const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(audio.musicVolume, 0);

    // Silenciar todo desde el panel.
    await tester.tap(find.text('Silenciar todo'));
    await tester.pump();
    expect(audio.muted, isTrue);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('destapa_music_track'), 'bolero');
    expect(prefs.getDouble('destapa_music_volume'), 0);
    expect(prefs.getBool('destapa_muted'), isTrue);

    // Al cerrar el panel de audio sigue la pausa, con las demás opciones.
    await tester.tap(find.text('Listo'));
    await tester.pumpAndSettle();
    for (final o in [
      'Continuar',
      'Fondo de pantalla',
      'Ver tutorial',
      'Cómo se juega',
      'Empezar desde cero'
    ]) {
      expect(find.text(o), findsOneWidget);
    }
    await tester.tap(find.text('Cómo se juega'));
    await tester.pumpAndSettle();
    expect(find.text('Entendido'), findsOneWidget);
    await tester.tap(find.text('Entendido'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(find.text('Continuar'), findsNothing);
  });

  testWidgets('Los botones de menú suenan al tocarlos', (tester) async {
    await start(tester);
    await tester.tap(find.byTooltip('Ajustes'));
    await tester.pumpAndSettle();
    expect(audio.played, [Sfx.boton]);
  });
}
