import 'package:flutter/material.dart';
import '../utils/amount_input_formatter.dart';
import '../utils/currency_formatter.dart';

class MovementKeypad extends StatelessWidget {
  const MovementKeypad(
      {super.key, required this.controller, required this.onChanged});
  final TextEditingController controller;
  final VoidCallback onChanged;

  void _press(String key) {
    final old = controller.value;
    final selection = old.selection;
    final end = selection.isValid ? selection.end : old.text.length;
    var start = selection.isValid ? selection.start : end;
    if (key == 'erase' && start == end) {
      if (start == 0) return;
      start--;
      if (start > 0 &&
          old.text[start] == CurrencyFormatter.current.thousandsSeparator)
        start--;
    }
    final text = key == 'clear'
        ? ''
        : old.text.replaceRange(start, end, key == 'erase' ? '' : key);
    controller.value = AmountInputFormatter()
        .formatEditUpdate(old, TextEditingValue(text: text));
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final currency = CurrencyFormatter.current;
    final keys = [
      '1',
      '2',
      '3',
      '4',
      '5',
      '6',
      '7',
      '8',
      '9',
      currency.decimalDigits == 0 ? 'clear' : currency.decimalSeparator,
      '0',
      'erase'
    ];
    return Column(mainAxisSize: MainAxisSize.min, children: [
      for (var row = 0; row < 4; row++)
        Row(children: [
          for (final key in keys.skip(row * 3).take(3))
            Expanded(
                child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: TextButton(
                      onPressed: () => _press(key),
                      style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                          backgroundColor: Colors.white.withValues(alpha: .08),
                          minimumSize: const Size(0, 54),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16))),
                      child: key == 'erase'
                          ? const Icon(Icons.backspace_outlined,
                              semanticLabel: 'Borrar dígito', size: 21)
                          : Text(key == 'clear' ? 'C' : key,
                              semanticsLabel:
                                  key == 'clear' ? 'Borrar monto' : null,
                              style: const TextStyle(
                                  fontSize: 21, fontWeight: FontWeight.w500)),
                    ))),
        ])
    ]);
  }
}
