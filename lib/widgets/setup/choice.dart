import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'motion.dart';

class SetupChoice extends StatelessWidget {
  const SetupChoice(
      {super.key,
      required this.leading,
      required this.title,
      this.detail,
      this.onTap,
      this.selected,
      this.trailing});
  final Widget leading;
  final String title;
  final String? detail;
  final VoidCallback? onTap;
  final bool? selected;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final active = selected == true;
    final color = scheme.brightness == Brightness.dark
        ? const Color(0xff96f6c8)
        : const Color(0xff087253);
    final shape = BorderRadius.circular(16);
    return Semantics(
        selected: selected,
        button: onTap != null,
        child: AnimatedContainer(
            duration: setupTime(context, 160),
            curve: setupCurve,
            decoration: BoxDecoration(
                borderRadius: shape,
                color: active ? color.withValues(alpha: .09) : scheme.surface,
                border: Border.all(
                    color: active
                        ? color
                        : scheme.onSurface.withValues(alpha: .15))),
            child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                    borderRadius: shape,
                    onTap: onTap == null
                        ? null
                        : () {
                            if (selected != null)
                              HapticFeedback.selectionClick();
                            onTap!();
                          },
                    child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 15),
                        child: Row(children: [
                          leading,
                          const SizedBox(width: 12),
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text(title,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700)),
                                if (detail != null)
                                  Text(detail!,
                                      style:
                                          Theme.of(context).textTheme.bodySmall)
                              ])),
                          const SizedBox(width: 6),
                          trailing ??
                              (selected == null
                                  ? const Icon(Icons.chevron_right_rounded)
                                  : AnimatedSwitcher(
                                      duration: setupTime(context, 160),
                                      transitionBuilder: (child, a) =>
                                          ScaleTransition(
                                              scale: Tween(begin: .85, end: 1.0)
                                                  .animate(a),
                                              child: FadeTransition(
                                                  opacity: a, child: child)),
                                      child: Icon(
                                          active
                                              ? Icons.check_circle_rounded
                                              : Icons.circle_outlined,
                                          key: ValueKey(active),
                                          color:
                                              active ? color : scheme.outline,
                                          size: 21)))
                        ]))))));
  }
}
