import 'package:flutter/material.dart';

/// Mantiene los formularios, la posición de las listas y los streams al navegar.
class SectionStack extends StatefulWidget {
  const SectionStack({super.key, required this.index, required this.children});
  final int index;
  final List<Widget> children;
  @override
  State<SectionStack> createState() => _SectionStackState();
}

class _SectionStackState extends State<SectionStack>
    with SingleTickerProviderStateMixin {
  late final controller = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 190), value: 1);
  late final progress =
      controller.drive(CurveTween(curve: Curves.easeOutCubic));
  @override
  void didUpdateWidget(SectionStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index != oldWidget.index &&
        !MediaQuery.disableAnimationsOf(context)) controller.forward(from: 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) controller.value = 1;
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: progress,
      child: IndexedStack(index: widget.index, children: [
        for (final (i, page) in widget.children.indexed)
          TickerMode(enabled: i == widget.index, child: page)
      ]),
      builder: (_, child) => Opacity(
          opacity: .78 + .22 * progress.value,
          child: Transform.translate(
              offset: Offset(0, 7 * (1 - progress.value)), child: child)));
}
