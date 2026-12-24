import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Observa cambios confirmados y deja la ruta montada durante la transición.
class SessionTransition extends StatefulWidget {
  final Stream<String?> sessions;
  final Widget child;
  const SessionTransition(
      {super.key, required this.sessions, required this.child});
  @override
  State<SessionTransition> createState() => _SessionTransitionState();
}

class _SessionTransitionState extends State<SessionTransition>
    with SingleTickerProviderStateMixin {
  late final controller = AnimationController(vsync: this, value: 1);
  late final StreamSubscription<String?> subscription;
  bool ready = false;
  String? uid;
  @override
  void initState() {
    super.initState();
    subscription = widget.sessions.distinct().listen((value) {
      if (!mounted) return;
      uid = value;
      if (ready) {
        final reduced = MediaQuery.disableAnimationsOf(context);
        controller.duration = Duration(
            milliseconds: reduced
                ? 140
                : value == null
                    ? 620
                    : 820);
        controller.forward(from: 0);
      }
      ready = true;
    });
  }

  @override
  void dispose() {
    subscription.cancel();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
        animation: controller,
        child: widget.child,
        builder: (context, child) {
          final t = controller.value;
          final leaving = uid == null;
          final reveal =
              Interval(reduced ? 0 : .61, 1, curve: Curves.easeInOutCubic)
                  .transform(t);
          final arrive = Curves.easeOutCubic.transform((t / .46).clamp(0, 1));
          return Stack(fit: StackFit.expand, children: [
            ExcludeSemantics(
                excluding: t < 1,
                child: AbsorbPointer(absorbing: t < 1, child: child)),
            if (t < 1)
              IgnorePointer(
                  child: Opacity(
                      opacity: 1 - reveal,
                      child: DecoratedBox(
                          decoration: const BoxDecoration(
                              gradient: RadialGradient(radius: 1.15, colors: [
                            Color(0xff104654),
                            AppTheme.navyFixed
                          ])),
                          child: Center(
                              child: SafeArea(
                                  child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            SizedBox.square(
                                                dimension: 132,
                                                child: Stack(
                                                    alignment: Alignment.center,
                                                    children: [
                                                      if (!reduced)
                                                        for (final i in [0, 1])
                                                          Transform.rotate(
                                                              angle: (leaving
                                                                      ? -1
                                                                      : 1) *
                                                                  (t * 3.2 +
                                                                      i *
                                                                          math
                                                                              .pi),
                                                              child: SizedBox.square(
                                                                  dimension: 106 +
                                                                      i * 20.0,
                                                                  child: CircularProgressIndicator(
                                                                      value: .08 +
                                                                          .36 *
                                                                              arrive,
                                                                      strokeWidth:
                                                                          2,
                                                                      strokeCap:
                                                                          StrokeCap
                                                                              .round,
                                                                      color: AppTheme
                                                                          .secondaryFixed
                                                                          .withValues(
                                                                              alpha: i == 0 ? 0.95 : .36)))),
                                                      Transform.scale(
                                                          scale: reduced
                                                              ? 1
                                                              : leaving
                                                                  ? 1 - .22 * t
                                                                  : .64 +
                                                                      .36 *
                                                                          arrive +
                                                                      .12 *
                                                                          reveal,
                                                          child: Image.asset(
                                                              'assets/images/logomonedo_new.png',
                                                              width: 80,
                                                              height: 80))
                                                    ])),
                                            const SizedBox(height: 16),
                                            Opacity(
                                                opacity: reduced ? 1 : arrive,
                                                child: Transform.translate(
                                                    offset: Offset(
                                                        0,
                                                        reduced
                                                            ? 0
                                                            : 12 *
                                                                (1 - arrive)),
                                                    child: Text(
                                                        leaving
                                                            ? 'Hasta pronto'
                                                            : 'Monedo',
                                                        style: const TextStyle(
                                                            fontFamily:
                                                                'sans-serif',
                                                            decoration:
                                                                TextDecoration
                                                                    .none,
                                                            color: Colors.white,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            fontSize: 25,
                                                            letterSpacing:
                                                                -.6))))
                                          ])))))))
          ]);
        });
  }
}
