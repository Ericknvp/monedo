import 'package:flutter/material.dart';
import 'choice.dart';
import 'stage.dart';

class SetupSummary extends StatelessWidget {
  const SetupSummary({super.key, required this.rows, required this.edit});
  final Map<SetupStage, String> rows;
  final ValueChanged<SetupStage> edit;
  @override
  Widget build(BuildContext context) => Column(children: [
        for (final row in rows.entries)
          Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SetupChoice(
                  leading: Icon(switch (row.key) {
                    SetupStage.currency => Icons.currency_exchange,
                    SetupStage.accounts => Icons.wallet_outlined,
                    SetupStage.categories => Icons.grid_view_rounded,
                    _ => Icons.flag_outlined
                  }),
                  title: row.key.label,
                  detail: row.value,
                  onTap: () => edit(row.key),
                  trailing: const Icon(Icons.edit_outlined, size: 19)))
      ]);
}
