import 'package:flutter/material.dart';

/// La zona táctil no se mueve. Solo se transforma el contenido de la tarjeta.
class InteractiveSurface extends StatefulWidget {
  const InteractiveSurface(
      {super.key, required this.child, required this.onTap, this.borderRadius});
  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius? borderRadius;
  @override
  State<InteractiveSurface> createState() => _InteractiveSurfaceState();
}

class _InteractiveSurfaceState extends State<InteractiveSurface> {
  bool pressed = false, hovered = false;
  @override
  Widget build(BuildContext context) {
    final still =
        MediaQuery.disableAnimationsOf(context) || widget.onTap == null;
    final duration = Duration(
        milliseconds: still
            ? 0
            : pressed
                ? 95
                : 165);
    return InkWell(
        onTap: widget.onTap,
        borderRadius: widget.borderRadius,
        onHighlightChanged: (v) {
          if (mounted && pressed != v) setState(() => pressed = v);
        },
        onHover: (v) {
          if (hovered != v) setState(() => hovered = v);
        },
        child: AnimatedScale(
            duration: duration,
            curve: Curves.easeOutCubic,
            scale: !still && pressed ? 0.986 : 1,
            child: AnimatedSlide(
                offset: !still && hovered && !pressed
                    ? const Offset(0, -.009)
                    : Offset.zero,
                duration: duration,
                curve: Curves.easeOutCubic,
                child: widget.child)));
  }
}
