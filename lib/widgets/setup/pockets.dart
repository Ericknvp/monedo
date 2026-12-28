import 'package:flutter/material.dart';
import '../../models/account.dart';
import '../../screens/accounts_screen.dart';
import '../../utils/currency_formatter.dart';
import 'choice.dart';
import 'reveal.dart';

class SetupPockets extends StatelessWidget {
  const SetupPockets({super.key, required this.accounts, required this.add});
  final List<AccountModel> accounts;
  final ValueChanged<PocketPreset?> add;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final a in accounts)
          SetupReveal(
              key: ValueKey(a.id),
              child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SetupChoice(
                      leading:
                          const Icon(Icons.account_balance_wallet_outlined),
                      title: a.name,
                      detail: CurrencyFormatter.format(a.balance),
                      selected: true))),
        if (accounts.isNotEmpty)
          const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('Añadir otro bolsillo')),
        for (final p in const [
          (
            PocketPreset.cash,
            Icons.payments_outlined,
            'Efectivo',
            'Billetes y monedas'
          ),
          (
            PocketPreset.bank,
            Icons.account_balance_outlined,
            'Cuenta bancaria',
            'Ahorros o cuenta corriente'
          ),
          (
            PocketPreset.wallet,
            Icons.phone_android_rounded,
            'Billetera digital',
            'Dinero en aplicaciones'
          )
        ]) ...[
          SetupChoice(
              leading: Icon(p.$2),
              title: p.$3,
              detail: p.$4,
              onTap: () => add(p.$1)),
          const SizedBox(height: 10)
        ],
        OutlinedButton.icon(
            onPressed: () => add(null),
            icon: const Icon(Icons.add),
            label: const Text('Otro bolsillo')),
      ]);
}
