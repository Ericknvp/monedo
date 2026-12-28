import 'package:flutter/material.dart';

class SetupNavigation extends StatelessWidget {
  const SetupNavigation(
      {super.key,
      required this.next,
      required this.label,
      this.back,
      this.skip,
      required this.saving});
  final VoidCallback? next, back, skip;
  final String label;
  final bool saving;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (skip != null)
            TextButton(
                onPressed: saving ? null : skip,
                child: const Text('Dejar para después')),
          Row(children: [
            if (back != null) ...[
              IconButton.outlined(
                  tooltip: 'Volver',
                  onPressed: saving ? null : back,
                  icon: const Icon(Icons.arrow_back_rounded)),
              const SizedBox(width: 12)
            ],
            Expanded(
                child: FilledButton(
                    onPressed: saving ? null : next,
                    style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 54),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 12),
                        backgroundColor: dark
                            ? const Color(0xff96f6c8)
                            : const Color(0xff0c3547),
                        foregroundColor:
                            dark ? const Color(0xff0c3547) : Colors.white),
                    child: saving
                        ? const SizedBox.square(
                            dimension: 21,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                                Flexible(
                                    child: Text(label,
                                        textAlign: TextAlign.center)),
                                const SizedBox(width: 10),
                                const Icon(Icons.arrow_forward_rounded,
                                    size: 20)
                              ])))
          ])
        ]));
  }
}
