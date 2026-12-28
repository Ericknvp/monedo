import 'package:flutter/material.dart';
import 'choice.dart';

class SetupCategoryGrid extends StatelessWidget {
  const SetupCategoryGrid(
      {super.key,
      required this.items,
      required this.enabled,
      required this.toggle});
  final Map<String, IconData> items;
  final Set<String> enabled;
  final VoidCallback? Function(String) toggle;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        final two = box.maxWidth >= MediaQuery.textScalerOf(context).scale(420);
        final dark = Theme.of(context).brightness == Brightness.dark;
        return Wrap(spacing: 10, runSpacing: 10, children: [
          for (final (i, e) in items.entries.indexed)
            SizedBox(
                width: two ? (box.maxWidth - 10) / 2 : box.maxWidth,
                child: SetupChoice(
                    title: e.key,
                    selected: enabled.contains(e.key),
                    leading: Icon(e.value,
                        size: 21,
                        color: !enabled.contains(e.key)
                            ? Theme.of(context).disabledColor
                            : HSLColor.fromAHSL(1, (i * 137 + 19) % 360.0, .58,
                                    dark ? .72 : .37)
                                .toColor()),
                    onTap: toggle(e.key)))
        ]);
      });
}
