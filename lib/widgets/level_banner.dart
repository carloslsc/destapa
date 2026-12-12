import 'dart:math';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../palette.dart';

/// Verde del destello y del letrero al completar el nivel.
const levelWinGreen = Color(0xFF22B455);

/// Rojo del letrero al fallar el nivel.
const levelLostRed = Color(0xFFD7262E);

/// Letrero en el centro de la pantalla ("¡Nivel completado!" o, con
/// [LevelBanner.failed], "¡Nivel fallido!"): entra de golpe (crece de más y
/// se asienta), late suavemente y se desvanece.
/// [progress] va de 0 (inicio) a 1 (terminado).
class LevelBanner extends StatelessWidget {
  const LevelBanner({
    super.key,
    required this.progress,
    this.reduced = false,
    this.text = '¡Nivel completado!',
    this.subtitle,
    this.colors = const [Color(0xFF2FC764), Color(0xFF16803A)],
    this.tilt = -0.04,
  });

  /// Letrero rojo al tocar un chile.
  const LevelBanner.failed({
    super.key,
    required this.progress,
    this.reduced = false,
    this.text = '¡Nivel fallido!',
    this.subtitle,
  })  : colors = const [Color(0xFFE8473C), Color(0xFF9E1219)],
        tilt = 0.04;

  final double progress;
  final String text;

  /// Línea chica abajo del texto principal.
  final String? subtitle;

  /// Degradado del fondo (arriba y abajo).
  final List<Color> colors;

  /// Inclinación del letrero (radianes).
  final double tilt;

  /// Con "reducir movimiento" solo aparece y desaparece, sin crecer.
  final bool reduced;

  @override
  Widget build(BuildContext context) {
    final t = progress;
    if (t <= 0 || t >= 1) return const SizedBox.shrink();

    final opacity = t < 0.06
        ? t / 0.06
        : t > 0.82
            ? 1 - (t - 0.82) / 0.18
            : 1.0;
    final double scale;
    if (reduced) {
      scale = 1;
    } else if (t < 0.12) {
      scale = 0.3 + 0.9 * Curves.easeOut.transform(t / 0.12);
    } else if (t < 0.22) {
      scale = 1.2 - 0.2 * Curves.easeInOut.transform((t - 0.12) / 0.1);
    } else {
      scale = 1 + 0.03 * sin((t - 0.22) * pi * 6);
    }

    return IgnorePointer(
      child: Center(
        child: Opacity(
          opacity: opacity.clamp(0.0, 1.0),
          child: Transform.rotate(
            angle: reduced ? 0 : tilt,
            child: Transform.scale(
              scale: scale,
              child: Semantics(
                liveRegion: true,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: colors,
                    ),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: Pal.cream, width: 4),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x66000000),
                        blurRadius: 18,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          text,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.bungee(
                            fontSize: 32,
                            height: 1.1,
                            color: Pal.cream,
                            shadows: const [
                              Shadow(
                                  color: Color(0x80000000),
                                  offset: Offset(0, 3)),
                            ],
                          ),
                        ),
                        if (subtitle != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              subtitle!,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.figtree(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: Pal.cream,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
