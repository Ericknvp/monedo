import 'package:flutter/material.dart';

/// Entrada animada sutil (fade + slide hacia arriba) para ítems de lista.
///
/// Al no tener `key`, Flutter reutiliza el mismo State en la misma posición
/// del árbol entre reconstrucciones (p. ej. cuando un StreamBuilder emite de
/// nuevo tras agregar/editar un movimiento), así que `initState` -y por lo
/// tanto la animación- solo se dispara la primera vez que el ítem aparece,
/// no en cada actualización del stream.
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final Duration delay;

  const FadeSlideIn(
      {super.key, required this.child, this.delay = Duration.zero});

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );
  late final Animation<double> _fade =
      CurvedAnimation(parent: _controller, curve: Curves.easeOut);
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, 0.05),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

  @override
  void initState() {
    super.initState();
    Future.delayed(
        widget.delay > const Duration(milliseconds: 160)
            ? const Duration(milliseconds: 160)
            : widget.delay, () {
      if (mounted && !_controller.isCompleted) _controller.forward();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) _controller.value = 1;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}
