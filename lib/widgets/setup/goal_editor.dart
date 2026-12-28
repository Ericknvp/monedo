import 'package:flutter/material.dart';
import '../../utils/amount_input_formatter.dart';
import '../../utils/currency_formatter.dart';
import 'goal_draft.dart';
import 'motion.dart';

class SetupGoalEditor extends StatefulWidget {
  const SetupGoalEditor(
      {super.key, required this.draft, required this.changed});
  final SetupGoalDraft draft;
  final VoidCallback changed;
  @override
  State<SetupGoalEditor> createState() => _EditorState();
}

class _EditorState extends State<SetupGoalEditor> {
  late final title = TextEditingController(text: widget.draft.title);
  @override
  void dispose() {
    title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.draft;
    final c = CurrencyFormatter.current;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 8, runSpacing: 4, children: [
        for (final name in ['Viaje', 'Emergencias', 'Estudios'])
          ChoiceChip(
              label: Text(name),
              selected: d.title == name,
              onSelected: (_) {
                title.text = d.title = name;
                widget.changed();
              })
      ]),
      const SizedBox(height: 18),
      TextField(
          controller: title,
          decoration: const InputDecoration(labelText: 'Nombre de la meta'),
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          onChanged: (s) {
            d.title = s;
            widget.changed();
          }),
      const SizedBox(height: 18),
      for (final target in [true, false]) ...[
        TextFormField(
            initialValue: target ? d.target : d.saved,
            keyboardType:
                TextInputType.numberWithOptions(decimal: c.decimalDigits > 0),
            inputFormatters: [AmountInputFormatter()],
            textInputAction:
                target ? TextInputAction.next : TextInputAction.done,
            decoration: InputDecoration(
                labelText: target ? 'Quiero ahorrar' : 'Ya tengo (opcional)',
                prefixText: '${c.symbol} ',
                suffixText: c.code,
                errorMaxLines: 3,
                errorText: target
                    ? (d.target.isNotEmpty && (d.amount ?? 0) <= 0
                        ? 'Escribe un importe positivo'
                        : null)
                    : (d.saved.isNotEmpty &&
                            (d.initial == null ||
                                d.initial! < 0 ||
                                d.initial! > (d.amount ?? 0))
                        ? 'El ahorro debe estar entre cero y el objetivo'
                        : null)),
            onChanged: (s) {
              if (target) {
                d.target = s;
              } else {
                d.saved = s;
              }
              widget.changed();
            }),
        const SizedBox(height: 16)
      ],
      TweenAnimationBuilder<double>(
          duration: setupTime(context),
          tween: Tween(end: d.progress),
          curve: setupCurve,
          builder: (_, v, child) => LinearProgressIndicator(
              value: v, minHeight: 8, borderRadius: BorderRadius.circular(8))),
      const SizedBox(height: 10),
      Text(
          '${(d.progress * 100).floor()} % ahorrado · El ahorro inicial no se descuenta de tus bolsillos.',
          style: Theme.of(context).textTheme.bodySmall)
    ]);
  }
}
