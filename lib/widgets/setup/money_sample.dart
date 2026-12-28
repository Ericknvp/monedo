import 'package:flutter/material.dart';
import 'motion.dart';

class MoneySample extends StatelessWidget {
  const MoneySample(this.value, {super.key});
  final String value;
  @override
  Widget build(BuildContext context) => FittedBox(
      fit: BoxFit.scaleDown,
      child: AnimatedSwitcher(
          duration: setupTime(context, 180),
          transitionBuilder: (child, a) => SlideTransition(
              position: Tween(begin: const Offset(0, .14), end: Offset.zero)
                  .animate(a),
              child: FadeTransition(opacity: a, child: child)),
          child: Text(value,
              key: ValueKey(value),
              maxLines: 1,
              style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.8,
                  color: Colors.white,
                  fontFeatures: [FontFeature.tabularFigures()]))));
}
