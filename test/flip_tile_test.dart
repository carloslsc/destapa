import 'package:destapa/widgets/flip_tile.dart';
import 'package:destapa/widgets/lid_burst.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  for (final (name, value) in [('un ingrediente', 3), ('un chile', 0)]) {
    testWidgets('Destapar $name lanza la tapa sin errores', (tester) async {
      var open = false;
      late StateSetter set;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Center(
            child: StatefulBuilder(builder: (context, setState) {
              set = setState;
              // LayoutBuilder como en el tablero real: ahí ocurría el error.
              return LayoutBuilder(
                builder: (context, _) => SizedBox(
                  width: 64,
                  height: 64,
                  child: FlipTile(
                    value: value,
                    open: open,
                    late: false,
                    won: false,
                    hit: value == 0,
                    delay: Duration.zero,
                    marks: const {},
                    semanticLabel: '',
                    onTap: () {},
                    onLongPress: (_) {},
                  ),
                ),
              );
            }),
          ),
        ),
      ));

      set(() => open = true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byType(LidBurst), findsOneWidget);

      // Al terminar el vuelo, la tapa se quita del Overlay.
      await tester.pump(const Duration(milliseconds: 1100));
      expect(find.byType(LidBurst), findsNothing);
    });
  }
}
