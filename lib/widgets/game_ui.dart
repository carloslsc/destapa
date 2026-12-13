import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../audio.dart';
import '../palette.dart';
import '../fonts.dart';

/// Piezas de interfaz con estilo de videojuego de celular: botones
/// "gorditos" con canto que se hunden al presionarlos, paneles con listón y
/// controles grandes.

/// Colores de un botón: cara, canto (la parte de abajo que da relieve) y
/// texto.
@immutable
class ButtonColors {
  const ButtonColors(this.face, this.lip, this.ink);

  final Color face;
  final Color lip;
  final Color ink;

  static const green =
      ButtonColors(Color(0xFF3CC46B), Color(0xFF1C7A3C), Colors.white);
  static const orange =
      ButtonColors(Color(0xFFF2A007), Color(0xFFA9650A), Colors.white);
  static const turquoise =
      ButtonColors(Color(0xFF22A9B5), Color(0xFF12707A), Colors.white);
  static const pink =
      ButtonColors(Color(0xFFE4378C), Color(0xFF981556), Colors.white);
  static const red =
      ButtonColors(Color(0xFFE5484D), Color(0xFF9E1C22), Colors.white);
  static const cream =
      ButtonColors(Color(0xFFFFF4E0), Color(0xFFCDAE82), Color(0xFF3B2314));
  static const disabled =
      ButtonColors(Color(0xFFD5CCC0), Color(0xFFA39A8E), Color(0xFF7A7166));
}

/// Tamaños de [ChunkyButton].
enum ChunkySize { small, medium, big }

/// Colores fijos de los paneles (no cambian con el fondo elegido).
class PanelPal {
  static const face = Color(0xFFFFF4E0);
  static const border = Color(0xFF7E3419);
  static const ink = Color(0xFF3B2314);
  static const muted = Color(0xFF7A5A45);
  static const well = Color(0xFFF3E1C4);
}

const _textShadow = [Shadow(color: Color(0x66000000), offset: Offset(0, 2))];

/// Base de los botones con relieve: lleva la cuenta de si está presionado,
/// suena y vibra al tocarlo.
class _Pressable extends StatefulWidget {
  const _Pressable({
    required this.onPressed,
    required this.builder,
  });

  final VoidCallback? onPressed;
  final Widget Function(bool pressed) builder;

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _pressed = false;

  void _set(bool v) {
    if (_pressed != v) setState(() => _pressed = v);
  }

  void _tap() {
    HapticFeedback.selectionClick();
    // Primero la acción: si silencia, el clic ya no suena; si activa el
    // sonido, el clic lo confirma.
    widget.onPressed!();
    GameAudio.shared.play(Sfx.boton);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        onTap: enabled ? _tap : null,
        child: widget.builder(_pressed && enabled),
      ),
    );
  }
}

/// Cara con degradado sobre un canto más oscuro; al presionarla baja.
Widget _relief({
  required bool pressed,
  required ButtonColors c,
  required double depth,
  required BorderRadius radius,
  required EdgeInsets padding,
  required Widget child,
  BoxShape shape = BoxShape.rectangle,
}) {
  final down = pressed ? depth - 1.5 : 0.0;
  final round = shape == BoxShape.circle;
  return Padding(
    padding: EdgeInsets.only(top: down),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: c.lip,
        shape: shape,
        borderRadius: round ? null : radius,
        boxShadow: [
          BoxShadow(
            color: const Color(0x47000000),
            blurRadius: 8,
            offset: Offset(0, 5 - down / 2),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: depth - down),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            shape: shape,
            borderRadius: round ? null : radius,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color.lerp(c.face, Colors.white, 0.22)!, c.face],
            ),
            border: Border.all(
                color: Color.lerp(c.face, Colors.white, 0.45)!, width: 1.5),
          ),
          child: child,
        ),
      ),
    ),
  );
}

/// Botón principal de los menús.
class ChunkyButton extends StatelessWidget {
  const ChunkyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.subtitle,
    this.colors = ButtonColors.green,
    this.size = ChunkySize.medium,
    this.badge,
    this.expand = true,
    this.vertical = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final String? subtitle;
  final ButtonColors colors;
  final ChunkySize size;

  /// Etiqueta chica en la esquina (por ejemplo "Pronto").
  final String? badge;

  /// Ocupa todo el ancho disponible.
  final bool expand;

  /// Ícono arriba y texto abajo (para cuadrícula de opciones).
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final c = onPressed != null ? colors : ButtonColors.disabled;
    final (depth, font, iconSize, pad, r) = switch (size) {
      ChunkySize.big => (7.0, 23.0, 34.0, 18.0, 22.0),
      ChunkySize.medium => (5.0, 17.0, 26.0, 13.0, 18.0),
      ChunkySize.small => (4.0, 14.0, 20.0, 9.0, 14.0),
    };
    final shadows = c.ink == Colors.white ? _textShadow : null;
    final title = Text(
      label,
      textAlign: TextAlign.center,
      maxLines: vertical ? 2 : 1,
      overflow: TextOverflow.ellipsis,
      style: GameFonts.display().copyWith(
          fontSize: vertical ? font * 0.82 : font,
          height: 1.1,
          color: c.ink,
          shadows: shadows),
    );
    final sub = subtitle == null
        ? null
        : Text(
            subtitle!,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GameFonts.body(
              fontSize: font * 0.62,
              fontWeight: FontWeight.w800,
              color: c.ink.withValues(alpha: 0.92),
              shadows: shadows,
            ),
          );
    final glyph = icon == null
        ? null
        : Icon(icon,
            size: vertical ? iconSize * 1.15 : iconSize,
            color: c.ink,
            shadows: shadows);

    final Widget content;
    if (vertical) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (glyph != null) glyph,
          const SizedBox(height: 4),
          title,
          if (sub != null) sub,
        ],
      );
    } else {
      final texts = Column(
        mainAxisSize: MainAxisSize.min,
        children: [title, if (sub != null) sub],
      );
      content = Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (glyph != null) ...[glyph, SizedBox(width: pad * 0.6)],
          expand ? Flexible(child: texts) : texts,
        ],
      );
    }

    final button = _Pressable(
      onPressed: onPressed,
      builder: (pressed) => _relief(
        pressed: pressed,
        c: c,
        depth: depth,
        radius: BorderRadius.circular(r),
        padding: EdgeInsets.symmetric(
            horizontal: vertical ? 4 : pad * 1.5,
            vertical: vertical ? pad * 0.9 : pad),
        child: content,
      ),
    );
    if (badge == null) return button;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        button,
        Positioned(
          top: -9,
          right: -6,
          child: IgnorePointer(
            child: Transform.rotate(
              angle: 0.12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: PanelPal.face,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: PanelPal.border, width: 2),
                  boxShadow: const [
                    BoxShadow(
                        color: Color(0x40000000),
                        blurRadius: 4,
                        offset: Offset(0, 2)),
                  ],
                ),
                child: Text(
                  badge!.toUpperCase(),
                  style: GameFonts.body(
                    fontSize: 11,
                    letterSpacing: 0.6,
                    fontWeight: FontWeight.w900,
                    color: PanelPal.border,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Botón redondo con ícono (silenciar, ajustes, cerrar, flechas).
class ChunkyIconButton extends StatelessWidget {
  const ChunkyIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    this.colors = ButtonColors.cream,
    this.size = 46,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;
  final ButtonColors colors;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = onPressed != null ? colors : ButtonColors.disabled;
    final depth = size * 0.09;
    return Tooltip(
      message: tooltip,
      child: _Pressable(
        onPressed: onPressed,
        builder: (pressed) => SizedBox(
          width: size,
          height: size + depth,
          child: _relief(
            pressed: pressed,
            c: c,
            depth: depth,
            radius: BorderRadius.zero,
            shape: BoxShape.circle,
            padding: EdgeInsets.zero,
            child: Center(
              child: Icon(icon,
                  size: size * 0.55,
                  color: c.ink,
                  shadows: c.ink == Colors.white ? _textShadow : null),
            ),
          ),
        ),
      ),
    );
  }
}

/// Panel de menú: tarjeta crema con borde de barro, listón con el título
/// arriba y botón para cerrar en la esquina.
class GamePanel extends StatelessWidget {
  const GamePanel({
    super.key,
    required this.title,
    required this.child,
    this.icon,
    this.onClose,
  });

  final String title;
  final IconData? icon;
  final Widget child;

  /// Si es null, no hay botón de cerrar.
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    return PalTone(
      dark: false,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 24),
            decoration: BoxDecoration(
              color: PanelPal.face,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: PanelPal.border, width: 4),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x66000000),
                    blurRadius: 24,
                    offset: Offset(0, 10)),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(18, 44, 18, 20),
                      child: child,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 56,
            right: 56,
            child: Center(child: _Ribbon(title: title, icon: icon)),
          ),
          if (onClose != null)
            Positioned(
              top: 6,
              right: -8,
              child: ChunkyIconButton(
                icon: Icons.close_rounded,
                tooltip: 'Cerrar',
                colors: ButtonColors.red,
                size: 44,
                onPressed: onClose,
              ),
            ),
        ],
      ),
    );
  }
}

class _Ribbon extends StatelessWidget {
  const _Ribbon({required this.title, this.icon});

  final String title;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 9),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Pal.clayLight, Pal.clay],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PanelPal.face, width: 3),
        boxShadow: const [
          BoxShadow(
              color: Color(0x55000000), blurRadius: 8, offset: Offset(0, 4)),
        ],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, color: Pal.cream, size: 24, shadows: _textShadow),
              const SizedBox(width: 8),
            ],
            Text(
              title,
              style: GameFonts.display(
                  fontSize: 22,
                  height: 1.1,
                  color: Pal.cream,
                  shadows: _textShadow),
            ),
          ],
        ),
      ),
    );
  }
}

/// Muestra un [GamePanel] al centro, con la pantalla oscurecida detrás y
/// una entrada con rebote.
Future<T?> showGamePanel<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool dismissible = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: dismissible,
    barrierLabel: 'Cerrar',
    barrierColor: const Color(0xB3000000),
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (context, _, __) => SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Material(
              type: MaterialType.transparency,
              child: builder(context),
            ),
          ),
        ),
      ),
    ),
    transitionBuilder: (context, anim, _, child) {
      final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
      if (reduce) return FadeTransition(opacity: anim, child: child);
      final pop = CurvedAnimation(
          parent: anim, curve: Curves.easeOutBack, reverseCurve: Curves.easeIn);
      return FadeTransition(
        opacity: anim,
        child: ScaleTransition(
          scale: Tween(begin: 0.82, end: 1.0).animate(pop),
          child: child,
        ),
      );
    },
  );
}

/// Título chico de sección dentro de un panel.
class PanelSection extends StatelessWidget {
  const PanelSection(this.text, {super.key, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: Pal.clay),
            const SizedBox(width: 6),
          ],
          Text(
            text.toUpperCase(),
            style: GameFonts.body(
              fontSize: 13,
              letterSpacing: 0.9,
              fontWeight: FontWeight.w900,
              color: Pal.clay,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child:
                Container(height: 2, color: Pal.clay.withValues(alpha: 0.25)),
          ),
        ],
      ),
    );
  }
}

/// Recuadro hundido para agrupar controles dentro de un panel.
class PanelWell extends StatelessWidget {
  const PanelWell({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: PanelPal.well,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0x33B5532B), width: 1.5),
      ),
      child: child,
    );
  }
}

/// Barra de volumen gruesa, con ícono, nombre y porcentaje.
class GameSlider extends StatelessWidget {
  const GameSlider({
    super.key,
    required this.name,
    required this.icon,
    required this.value,
    required this.onChanged,
    this.onChangeEnd,
  });

  final String name;
  final IconData icon;
  final double value;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;

  @override
  Widget build(BuildContext context) {
    final pct = (value * 100).round();
    final label = GameFonts.body(
        fontSize: 15, fontWeight: FontWeight.w900, color: PanelPal.ink);
    // Nombre y porcentaje arriba; la barra usa todo el ancho (cabe en
    // pantallas chicas).
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: const BoxDecoration(
            color: Pal.marigold,
            shape: BoxShape.circle,
          ),
          child:
              Icon(icon, color: Colors.white, size: 21, shadows: _textShadow),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Expanded(child: Text(name, style: label)),
                    Text(
                      '$pct %',
                      style: label.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: PanelPal.muted),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 34,
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 12,
                    activeTrackColor: Pal.marigold,
                    inactiveTrackColor: const Color(0x33B5532B),
                    thumbColor: Colors.white,
                    overlayColor: Pal.marigold.withValues(alpha: 0.2),
                    thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 12,
                        elevation: 3,
                        pressedElevation: 5),
                    trackShape: const RoundedRectSliderTrackShape(),
                    showValueIndicator: ShowValueIndicator.never,
                    tickMarkShape: SliderTickMarkShape.noTickMark,
                  ),
                  child: Slider(
                    value: value,
                    divisions: 20,
                    semanticFormatterCallback: (v) =>
                        '$name ${(v * 100).round()} por ciento',
                    onChanged: onChanged,
                    onChangeEnd: onChangeEnd,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Interruptor grande de encendido y apagado.
class GameToggle extends StatelessWidget {
  const GameToggle({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.icon,
  });

  final String label;
  final IconData? icon;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    const d = Duration(milliseconds: 180);
    return Semantics(
      toggled: value,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onChanged(!value);
          GameAudio.shared.play(Sfx.boton);
        },
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, color: PanelPal.ink, size: 24),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Text(
                label,
                style: GameFonts.body(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: PanelPal.ink),
              ),
            ),
            AnimatedContainer(
              duration: d,
              width: 66,
              height: 34,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color:
                    value ? ButtonColors.green.face : const Color(0xFFBFB3A3),
                borderRadius: BorderRadius.circular(17),
                border: Border.all(
                    color: value
                        ? ButtonColors.green.lip
                        : const Color(0xFF948878),
                    width: 2),
              ),
              child: AnimatedAlign(
                duration: d,
                curve: Curves.easeOutBack,
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                          color: Color(0x40000000),
                          blurRadius: 3,
                          offset: Offset(0, 1)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Selector con flechas a los lados: "◀ opción ▶".
class GameSelector extends StatelessWidget {
  const GameSelector({
    super.key,
    required this.title,
    required this.onPrevious,
    required this.onNext,
    this.subtitle,
    this.previousTooltip = 'Anterior',
    this.nextTooltip = 'Siguiente',
  });

  final String title;
  final String? subtitle;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final String previousTooltip;
  final String nextTooltip;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        ChunkyIconButton(
          icon: Icons.chevron_left_rounded,
          tooltip: previousTooltip,
          colors: ButtonColors.orange,
          size: 40,
          onPressed: onPrevious,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: Column(
              children: [
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: GameFonts.body(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: PanelPal.ink),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    textAlign: TextAlign.center,
                    style: GameFonts.body(
                        fontSize: 12.5, height: 1.3, color: PanelPal.muted),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        ChunkyIconButton(
          icon: Icons.chevron_right_rounded,
          tooltip: nextTooltip,
          colors: ButtonColors.orange,
          size: 40,
          onPressed: onNext,
        ),
      ],
    );
  }
}

/// Tarjeta de opción (modo de juego, dificultad): elegida, disponible o
/// bloqueada ("Próximamente").
class OptionCard extends StatelessWidget {
  const OptionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    this.selected = false,
    this.locked = false,
  });

  final IconData icon;
  final String title;
  final String text;
  final bool selected;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final accent = locked ? const Color(0xFFA39A8E) : ButtonColors.green.face;
    return Opacity(
      opacity: locked ? 0.75 : 1,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: locked ? const Color(0xFFEDE4D6) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? accent : const Color(0x33B5532B),
            width: selected ? 3 : 1.5,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
              child: Icon(locked ? Icons.lock_rounded : icon,
                  color: Colors.white, size: 26, shadows: _textShadow),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GameFonts.body(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: PanelPal.ink),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    text,
                    style: GameFonts.body(
                        fontSize: 13, height: 1.35, color: PanelPal.muted),
                  ),
                ],
              ),
            ),
            if (selected)
              Icon(Icons.check_circle_rounded, color: accent, size: 26),
          ],
        ),
      ),
    );
  }
}

/// Título en letras gruesas crema con contorno de barro y sombra, como el
/// logo del juego.
class OutlinedTitle extends StatelessWidget {
  const OutlinedTitle(this.text, {super.key, this.fontSize = 58});

  final String text;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final style = GameFonts.display(fontSize: fontSize, height: 1.05);
    return Stack(
      children: [
        Text(
          text,
          style: style.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = fontSize * 0.17
              ..strokeJoin = StrokeJoin.round
              ..color = Pal.clayDark,
            shadows: [
              Shadow(
                  color: const Color(0x66000000),
                  offset: Offset(0, fontSize * 0.1)),
            ],
          ),
        ),
        Text(text, style: style.copyWith(color: Pal.cream)),
      ],
    );
  }
}
