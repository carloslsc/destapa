import 'package:flutter/material.dart';

/// Colores del juego: tema de cocina mexicana (ollas de barro sobre un
/// mantel de rayas).
class Pal {
  // Barro de las ollas.
  static const clay = Color(0xFFB5532B);
  static const clayLight = Color(0xFFD9774A);
  static const clayDark = Color(0xFF7E3419);
  static const cream = Color(0xFFFFF4E0);

  /// Interior de una olla destapada con ingrediente.
  static const face = Color(0xFFFBEBD0);

  /// Interior de una olla destapada con chile.
  static const bombFace = Color(0xFF3B2314);

  /// Fondo del chile que tocó el jugador y de los que se revelan al perder.
  static const bomb = Color(0xFFC62F3A);

  /// Acento de selección (cempasúchil).
  static const marigold = Color(0xFFF2A007);

  // Color de cada ingrediente (para chips de notas y números).
  static const one = Color(0xFF7A4A2A); // frijol
  static const two = Color(0xFF9C6B00); // elote
  static const three = Color(0xFF3F7A2A); // aguacate

  // Mantel de rayas (tonos suaves para no competir con las pistas).
  static const clothBase = Color(0xFFF3E6CF);
  static const clothFringe = Color(0xFFD9C3A0);
  static const clothStripes = [
    Color(0xFFEEC7CF), // rosa mexicano suave
    Color(0xFFC9E2D6), // turquesa suave
    Color(0xFFF2DDA6), // mostaza suave
    Color(0xFFDCCDE3), // lila suave
  ];

  /// Color de una pista según su peligro (chiles en la línea):
  /// 0 verde, 1 amarillo, 2 naranja, 3 o más rojo.
  static const _danger = [
    Color(0xFF23864C),
    Color(0xFFE8C330),
    Color(0xFFEE8A2A),
    Color(0xFFC62F3A),
  ];

  /// Color del texto sobre cada nivel de peligro (contraste legible).
  static const _dangerInk = [
    Colors.white,
    Color(0xFF2A2410),
    Color(0xFF2A1A08),
    Colors.white,
  ];

  /// Nivel de peligro de 0 a 3 según los chiles de la línea.
  static int dangerLevel(int bombs) => bombs.clamp(0, 3);
  static Color danger(int bombs) => _danger[dangerLevel(bombs)];
  static Color dangerInk(int bombs) => _dangerInk[dangerLevel(bombs)];

  /// Tono oscuro: lo decide el fondo elegido ([PalTone]) o, si no hay, el
  /// tema del sistema.
  static bool _dark(BuildContext c) =>
      PalTone.maybeDark(c) ?? Theme.of(c).brightness == Brightness.dark;

  static Color page(BuildContext c) =>
      _dark(c) ? const Color(0xFF1E1511) : const Color(0xFFF5E9DA);
  static Color card(BuildContext c) =>
      _dark(c) ? const Color(0xFF2E211A) : const Color(0xFFFFFAF2);
  static Color ink(BuildContext c) =>
      _dark(c) ? const Color(0xFFF6E9DA) : const Color(0xFF3B2314);
  static Color muted(BuildContext c) =>
      _dark(c) ? const Color(0xFFC2A892) : const Color(0xFF7A5A45);
  static Color accent(BuildContext c) =>
      _dark(c) ? const Color(0xFFF0A27A) : clay;
  static Color good(BuildContext c) =>
      _dark(c) ? const Color(0xFF7BD389) : const Color(0xFF2E7D32);
  static Color bad(BuildContext c) => _dark(c) ? const Color(0xFFFF7A84) : bomb;

  static Color number(int v) {
    switch (v) {
      case 1:
        return one;
      case 2:
        return two;
      default:
        return three;
    }
  }
}

/// Fija el tono (claro u oscuro) de textos y tarjetas según el fondo
/// elegido, para que se lean sobre él.
class PalTone extends InheritedWidget {
  const PalTone({super.key, required this.dark, required super.child});

  final bool dark;

  static bool? maybeDark(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<PalTone>()?.dark;

  @override
  bool updateShouldNotify(PalTone old) => old.dark != dark;
}
