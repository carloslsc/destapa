import 'package:flutter/material.dart';

/// Fuentes del juego, incluidas en assets/fonts (no se descargan):
/// - Lilita One: títulos, botones, letreros y números. Gruesa y redondeada,
///   con cara de juego de celular.
/// - Fredoka: el resto del texto. Redondeada y amigable; es una fuente
///   variable, y su grosor (400 a 700) se elige con el eje "wght".
class GameFonts {
  static const displayFamily = 'LilitaOne';
  static const bodyFamily = 'Fredoka';

  static TextStyle display({
    double? fontSize,
    double? height,
    Color? color,
    List<Shadow>? shadows,
    double? letterSpacing,
  }) =>
      TextStyle(
        fontFamily: displayFamily,
        fontSize: fontSize,
        height: height,
        color: color,
        shadows: shadows,
        letterSpacing: letterSpacing,
      );

  static TextStyle body({
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
    Color? color,
    List<Shadow>? shadows,
    double? letterSpacing,
  }) {
    final w = weight(fontWeight);
    return TextStyle(
      fontFamily: bodyFamily,
      fontSize: fontSize,
      fontWeight: w,
      fontVariations: [FontVariation('wght', w.value.toDouble())],
      height: height,
      color: color,
      shadows: shadows,
      letterSpacing: letterSpacing,
    );
  }

  /// Fredoka va de 400 a 700; por defecto, 500 (se lee mejor en el
  /// celular que el 400).
  static FontWeight weight(FontWeight? w) {
    final v = (w?.value ?? 500).clamp(400, 700);
    return FontWeight.values.firstWhere((f) => f.value == v);
  }
}
