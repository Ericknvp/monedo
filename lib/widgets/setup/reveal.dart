import 'package:flutter/material.dart';
import 'motion.dart';

class SetupReveal extends StatelessWidget {
  const SetupReveal({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
      duration: setupTime(context, 230),
      curve: setupCurve,
      tween: Tween(begin: 0, end: 1),
      builder: (_, v, child) => Opacity(
          opacity: v,
          child: Transform.translate(
              offset: Offset(0, 10 * (1 - v)), child: child)),
      child: child);
}
