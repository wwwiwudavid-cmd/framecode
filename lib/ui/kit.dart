import 'package:flutter/material.dart';

/// The whole app uses one dark blue theme with black and blue gradients.
class Palette {
  Palette._();

  static const Color black = Color(0xFF04060D);
  static const Color night = Color(0xFF080F22);
  static const Color blue = Color(0xFF102A63);
  static const Color electric = Color(0xFF2F7CFF);
  static const Color cyan = Color(0xFF29D9F5);
  static const Color pink = Color(0xFFFF3D7F);
  static const Color paper = Color(0xFFFFFFFF);

  static const LinearGradient page = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[Color(0xFF04060D), Color(0xFF0B1E45), Color(0xFF050916)],
    stops: <double>[0.0, 0.55, 1.0],
  );

  static const LinearGradient accent = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[Color(0xFF2F7CFF), Color(0xFF29D9F5)],
  );

  static const LinearGradient hot = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[Color(0xFFFF3D7F), Color(0xFFFF8A4C)],
  );

  static const LinearGradient panel = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[Color(0xFF16213C), Color(0xFF0A1122)],
  );
}

/// A full screen background: black and blue gradient with two soft glows.
class PageBackground extends StatelessWidget {
  const PageBackground({super.key, required this.child, this.padding = EdgeInsets.zero});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: Palette.page),
      child: Stack(
        children: <Widget>[
          Positioned(
            top: -140,
            right: -110,
            child: _Glow(color: Palette.electric.withValues(alpha: 0.30), size: 320),
          ),
          Positioned(
            bottom: -160,
            left: -120,
            child: _Glow(color: Palette.cyan.withValues(alpha: 0.14), size: 320),
          ),
          Positioned.fill(child: Padding(padding: padding, child: child)),
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: <Color>[color, color.withValues(alpha: 0)]),
        ),
      ),
    );
  }
}

/// A rounded glass panel with a light edge.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.radius = 24,
    this.opacity = 0.72,
  });

  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Colors.white.withValues(alpha: opacity * 0.16),
            Colors.white.withValues(alpha: opacity * 0.04),
          ],
        ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        boxShadow: <BoxShadow>[
          BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 8)),
        ],
      ),
      child: child,
    );
  }
}

/// A button with a raised 3D look: gradient face, thick bottom shadow and a
/// light strip on top. It sinks when pressed.
class NeoButton extends StatefulWidget {
  const NeoButton({
    super.key,
    required this.child,
    this.onPressed,
    this.gradient = Palette.accent,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
    this.radius = 18,
    this.height,
    this.width,
    this.shadow = const Color(0xFF06173C),
    this.tooltip,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final Gradient gradient;
  final EdgeInsets padding;
  final double radius;
  final double? height;
  final double? width;
  final Color shadow;
  final String? tooltip;

  @override
  State<NeoButton> createState() => _NeoButtonState();
}

class _NeoButtonState extends State<NeoButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final bool enabled = widget.onPressed != null;
    final double lift = _down ? 1 : 4;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: enabled ? () => setState(() => _down = false) : null,
        onTapUp: enabled
            ? (_) {
                setState(() => _down = false);
                widget.onPressed!();
              }
            : null,
        child: Tooltip(
          message: widget.tooltip ?? '',
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 90),
            height: widget.height,
            width: widget.width,
            padding: widget.padding,
            transform: Matrix4.translationValues(0, lift, 0),
            decoration: BoxDecoration(
              gradient: widget.gradient,
              borderRadius: BorderRadius.circular(widget.radius),
              border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: widget.shadow,
                  offset: Offset(0, _down ? 1 : 5),
                  blurRadius: _down ? 3 : 10,
                ),
                BoxShadow(
                  color: Colors.white.withValues(alpha: 0.20),
                  offset: const Offset(0, -1),
                  blurRadius: 2,
                  spreadRadius: -1,
                ),
              ],
            ),
            child: Center(widthFactor: 1, heightFactor: 1, child: widget.child),
          ),
        ),
      ),
    );
  }
}

/// Icon only round button used in the tool bars.
class NeoIconButton extends StatefulWidget {
  const NeoIconButton({
    super.key,
    required this.icon,
    this.label,
    this.selected = false,
    this.onPressed,
    this.size = 44,
    this.badgeColor,
    this.tooltip,
  });

  final IconData icon;
  final String? label;
  final bool selected;
  final VoidCallback? onPressed;
  final double size;
  final Color? badgeColor;
  final String? tooltip;

  @override
  State<NeoIconButton> createState() => _NeoIconButtonState();
}

class _NeoIconButtonState extends State<NeoIconButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final bool on = widget.selected;
    final Color face = on ? (widget.badgeColor ?? Palette.pink) : const Color(0xFF1B2745);
    final Widget box = AnimatedContainer(
      duration: const Duration(milliseconds: 100),
      width: widget.size,
      height: widget.size,
      transform: Matrix4.translationValues(0, _down ? 1 : 3, 0),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: on
              ? <Color>[face.withValues(alpha: 0.95), face.withValues(alpha: 0.65)]
              : <Color>[const Color(0xFF243357), const Color(0xFF121B31)],
        ),
        borderRadius: BorderRadius.circular(widget.size * 0.42),
        border: Border.all(color: Colors.white.withValues(alpha: on ? 0.55 : 0.10)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.55),
            offset: Offset(0, _down ? 1 : 4),
            blurRadius: _down ? 2 : 8,
          ),
          if (on)
            BoxShadow(color: face.withValues(alpha: 0.45), blurRadius: 16, spreadRadius: 1),
        ],
      ),
      child: Icon(
        widget.icon,
        size: widget.size * 0.48,
        color: on ? Colors.white : Colors.white.withValues(alpha: 0.82),
      ),
    );
    final String? name = widget.label;
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) {
        setState(() => _down = false);
        widget.onPressed?.call();
      },
      child: Tooltip(
        message: widget.tooltip ?? widget.label ?? '',
        child: name == null
            ? box
            : SizedBox(
                width: widget.size + 8,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    box,
                    const SizedBox(height: 5),
                    Text(
                      name.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 8.5,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                        color: on ? Colors.white : Colors.white.withValues(alpha: 0.72),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

/// Small icon with a caption, used in the bottom action bar.
class ActionTile extends StatelessWidget {
  const ActionTile({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.active = false,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool active;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final Color tint = color ?? (active ? Palette.cyan : Colors.white);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 22, color: tint.withValues(alpha: onTap == null ? 0.35 : 0.9)),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: tint.withValues(alpha: onTap == null ? 0.35 : 0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A switch with the 3D look of the theme.
class NeoSwitch extends StatelessWidget {
  const NeoSwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 52,
        height: 30,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          gradient: value ? Palette.hot : const LinearGradient(colors: <Color>[Color(0xFF1D2742), Color(0xFF0D1527)]),
          borderRadius: BorderRadius.circular(30),
          boxShadow: <BoxShadow>[
            BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 6, offset: const Offset(0, 2)),
          ],
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 150),
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(colors: <Color>[Colors.white, Color(0xFFD7E3FF)]),
              boxShadow: <BoxShadow>[
                BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 4, offset: const Offset(0, 2)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Section title used in the sheets.
class SheetTitle extends StatelessWidget {
  const SheetTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 0.2),
    );
  }
}
