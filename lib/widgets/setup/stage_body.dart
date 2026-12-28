import 'package:flutter/material.dart';
import 'stage.dart';
import 'motion.dart';

class SetupBody extends StatelessWidget {
  const SetupBody(
      {super.key,
      required this.stage,
      required this.reverse,
      required this.child});
  final SetupStage stage;
  final bool reverse;
  final Widget child;
  @override
  Widget build(BuildContext context) => ClipRect(
      child: TweenAnimationBuilder<double>(
          key: ValueKey(stage),
          duration: setupTime(context, 240),
          curve: setupCurve,
          tween: Tween(begin: 0, end: 1),
          builder: (_, v, child) => Opacity(
              opacity: v,
              child: FractionalTranslation(
                  translation: Offset((reverse ? -.08 : .08) * (1 - v), 0),
                  child: child)),
          child: SingleChildScrollView(
              primary: false,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: child)));
}
