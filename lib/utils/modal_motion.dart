import 'package:flutter/material.dart';

Duration dialogDuration(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
AnimationStyle modalMotion(BuildContext context, {bool sheet = false}) {
  if (MediaQuery.disableAnimationsOf(context))
    return AnimationStyle.noAnimation;
  return AnimationStyle(
      duration: Duration(milliseconds: sheet ? 260 : 210),
      reverseDuration: const Duration(milliseconds: 165),
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic);
}

Widget revealDialog(BuildContext context, Animation<double> animation,
    Animation<double> secondary, Widget child) {
  final fade = animation.drive(CurveTween(curve: Curves.easeOutQuad));
  if (MediaQuery.disableAnimationsOf(context)) return child;
  final position = animation.drive(CurveTween(curve: Curves.easeOutCubic));
  return FadeTransition(
      opacity: fade,
      child: SlideTransition(
          position:
              Tween<Offset>(begin: const Offset(0, .014), end: Offset.zero)
                  .animate(position),
          child: ScaleTransition(
              scale: Tween<double>(begin: .975, end: 1).animate(position),
              child: child)));
}
