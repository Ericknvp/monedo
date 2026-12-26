import 'package:flutter/material.dart';
import '../utils/currency_formatter.dart';
import '../utils/money.dart';

double? movementSum(String expression) {
  final text = expression.replaceAll('−', '-').trim();
  final values = text.split(RegExp(r'[+-]'));
  final operators = RegExp(r'[+-]').allMatches(text).iterator;
  var total = 0;
  for (var i = 0; i < values.length; i++) {
    final value = CurrencyFormatter.parse(values[i]);
    if (value == null) return null;
    final subtract =
        i > 0 && operators.moveNext() && operators.current.group(0) == '-';
    total += subtract ? -cents(value) : cents(value);
    if (total.abs() > 4503599627370400) return null;
  }
  return units(total);
}

Future<double?> showMovementCalculator(BuildContext context, String initial) =>
    showDialog<double>(context: context, builder: (_) => _Calculator(initial));

class _Calculator extends StatefulWidget {
  final String initial;
  const _Calculator(this.initial);
  @override
  State<_Calculator> createState() => _CalculatorState();
}

class _CalculatorState extends State<_Calculator> {
  late final input = TextEditingController(text: widget.initial);
  final focus = FocusNode();
  @override
  void dispose() {
    input.dispose();
    focus.dispose();
    super.dispose();
  }

  void append(String sign) {
    final text = input.text.trim();
    if (text.isEmpty) return;
    final next = text.replaceFirst(RegExp(r'[+−-]$'), '') + sign;
    input.value = TextEditingValue(
        text: next, selection: TextSelection.collapsed(offset: next.length));
    focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
          scrollable: true,
          title: const Text('Calcular monto'),
          content: SizedBox(
              width: 340,
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                        controller: input,
                        focusNode: focus,
                        autofocus: true,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: InputDecoration(
                            labelText:
                                'Operación en ${CurrencyFormatter.current.code}',
                            hintText: '250 + 80 − 10')),
                    const SizedBox(height: 12),
                    Wrap(spacing: 8, children: [
                      for (final sign in ['+', '−'])
                        OutlinedButton(
                            onPressed: () => append(sign),
                            child: Text(sign,
                                style: const TextStyle(fontSize: 22))),
                      IconButton(
                          tooltip: 'Borrar operación',
                          onPressed: input.clear,
                          icon: const Icon(Icons.backspace_outlined))
                    ]),
                    const SizedBox(height: 12),
                    ValueListenableBuilder<TextEditingValue>(
                        valueListenable: input,
                        builder: (context, value, _) {
                          final result = movementSum(value.text);
                          return Text(
                              result == null
                                  ? 'Completa la operación'
                                  : CurrencyFormatter.format(result),
                              style: Theme.of(context).textTheme.titleLarge);
                        })
                  ])),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancelar')),
            ValueListenableBuilder<TextEditingValue>(
                valueListenable: input,
                builder: (context, value, _) {
                  final result = movementSum(value.text);
                  return FilledButton(
                      onPressed: result == null || result <= 0
                          ? null
                          : () => Navigator.pop(context, result),
                      child: const Text('Usar monto'));
                })
          ]);
}
