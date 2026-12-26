import 'package:flutter/material.dart';

/// Evita que AnimatedSize complete durante el propio cálculo del diseño
/// cuando se desactivan las animaciones.
class ResponsiveSize extends StatelessWidget {
  const ResponsiveSize({
    super.key,
    required this.duration,
    required this.alignment,
    required this.child,
  });

  final Duration duration;
  final Alignment alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context) || duration == Duration.zero) {
      return child;
    }
    return AnimatedSize(
      duration: duration,
      alignment: alignment,
      curve: Curves.easeOutCubic,
      child: child,
    );
  }
}
