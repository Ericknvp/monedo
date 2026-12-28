import 'package:flutter/material.dart';
import 'motion.dart';

class SetupProgress extends StatelessWidget {
  const SetupProgress(
      {super.key,
      required this.index,
      required this.total,
      required this.label});
  final int index, total;
  final String label;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? const Color(0xff96f6c8) : const Color(0xff087253);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Expanded(
            child: Text(label,
                style: TextStyle(color: accent, fontWeight: FontWeight.w700))),
        Text('Paso ${index + 1} de $total', style: theme.textTheme.labelLarge)
      ]),
      const SizedBox(height: 10),
      TweenAnimationBuilder<double>(
          tween: Tween(end: (index + 1) / total),
          duration: setupTime(context, 260),
          curve: setupCurve,
          builder: (_, value, child) => LinearProgressIndicator(
              value: value,
              minHeight: 6,
              borderRadius: BorderRadius.circular(6),
              color: accent,
              backgroundColor: accent.withValues(alpha: .13),
              semanticsLabel: 'Progreso de configuración'))
    ]);
  }
}
