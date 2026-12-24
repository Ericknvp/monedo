import 'package:flutter/services.dart';
import 'currency_formatter.dart';

/// Agrega el separador de miles (y respeta el decimal) de la moneda activa
/// mientras el usuario escribe un monto, para que no se vea "de corrido".
class AmountInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) return newValue;

    final c = CurrencyFormatter.current;
    final input = newValue.text.trim();
    final pasted = (input.length - oldValue.text.length).abs() > 1 &&
        input.length > oldValue.text.length;
    if (pasted) {
      final parsed = CurrencyFormatter.parse(input);
      if (parsed == null || parsed < 0) return oldValue;
      if (c.decimalDigits == 0 && input.contains(c.decimalSeparator))
        return oldValue;
    }
    if (input.contains(RegExp(r'[^0-9.,]'))) return oldValue;
    final parts = input.split(c.decimalSeparator);
    if (parts.length > 2) return oldValue;
    final hasDecimal = parts.length == 2;
    final legacyFraction = oldValue.text.contains(c.decimalSeparator);
    if (hasDecimal && c.decimalDigits == 0 && !legacyFraction) return oldValue;
    if (!pasted &&
        input.split(c.thousandsSeparator).length >
            oldValue.text.split(c.thousandsSeparator).length) return oldValue;
    var integerPart = parts.first.replaceAll(c.thousandsSeparator, '');
    if (integerPart.isEmpty && hasDecimal) integerPart = '0';
    final decimalPart = hasDecimal ? parts.last : '';
    if (decimalPart.contains(c.thousandsSeparator) || decimalPart.length > 2)
      return oldValue;
    if (integerPart.isEmpty) return const TextEditingValue();
    if ((double.tryParse(integerPart) ?? double.infinity) > 45035996273704)
      return oldValue;
    final buffer = StringBuffer();
    for (int i = 0; i < integerPart.length; i++) {
      if (i > 0 && (integerPart.length - i) % 3 == 0) {
        buffer.write(c.thousandsSeparator);
      }
      buffer.write(integerPart[i]);
    }

    var formatted = buffer.toString();
    if (hasDecimal) {
      formatted += '${c.decimalSeparator}$decimalPart';
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
