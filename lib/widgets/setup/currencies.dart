import 'package:flutter/material.dart';
import '../../utils/currency_formatter.dart';
import 'choice.dart';
import 'currency_search.dart';

class SetupCurrencies extends StatefulWidget {
  const SetupCurrencies({super.key, required this.value, required this.choose});
  final Currency? value;
  final ValueChanged<Currency> choose;
  @override
  State<SetupCurrencies> createState() => _CurrenciesState();
}

class _CurrenciesState extends State<SetupCurrencies> {
  final search = TextEditingController();
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = findCurrencies(search.text);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
          controller: search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Buscar moneda o código',
              suffixIcon: search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Limpiar',
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(search.clear)))),
      const SizedBox(height: 16),
      if (list.isEmpty)
        const Text(
            'No encontramos esa moneda. Prueba con otro nombre o código.'),
      for (final c in list) ...[
        if (search.text.isEmpty && (c == list.first || c == list[3]))
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 10),
            child: Text(
                c == list.first ? 'Monedas frecuentes' : 'Otras monedas',
                style: Theme.of(context).textTheme.labelLarge),
          ),
        SetupChoice(
            leading: SizedBox(
                width: 40,
                child: Text(c.code,
                    style: const TextStyle(fontWeight: FontWeight.w800))),
            title: c.name,
            detail:
                '${c.symbol}${CurrencyFormatter.formatNumber(12500, currency: c)}',
            selected: widget.value == c,
            onTap: () {
              FocusScope.of(context).unfocus();
              widget.choose(c);
            }),
        const SizedBox(height: 8)
      ]
    ]);
  }
}
